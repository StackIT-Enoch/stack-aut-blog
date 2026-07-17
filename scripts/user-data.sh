
set -euo pipefail

touch /var/log/user-data.log
exec > /var/log/user-data.log 2>&1

# shellcheck disable=SC2154
local_env () {
    DB_HOST="${database_endpoint%%:*}"
    DB_NAME="${database_name}"
    DB_USER="${database_user}"
    DB_PASS="${database_pass}"
    SITE_ADDR="https://blog.stack-enoch.com"
}
local_env

script_start=$(date '+%H:%M:%S')
echo "=== Starting script at ${script_start} ==="

if [ ! -f /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl ]; then
    echo "[$(date '+%H:%M:%S')] CloudWatch agent not found, installing..."
    dnf install -y amazon-cloudwatch-agent
fi

view_log() {
    tail -n 50 /opt/aws/amazon-cloudwatch-agent/logs/amazon-cloudwatch-agent.log
}

# CLOUDWATCH CONFIG / SETUP
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
    -a fetch-config \
    -m ec2 \
    -c ssm:AmazonCloudWatch-linux \
    -s

systemctl enable amazon-cloudwatch-agent

if systemctl is-active --quiet amazon-cloudwatch-agent; then
    echo "[$(date '+%H:%M:%S')] CWAgent is running"
elif view_log | grep "everything is ready"; then
    echo "Everything is ready. CWAgent is running"
else
    echo "[$(date '+%H:%M:%S')] CWAgent failed to start"
    view_log
fi

# EFS CREATION AND MOUNTING
echo "[$(date '+%H:%M:%S')] Creating and mounting EFS..."

FILE_SYSTEM_ID="${file_system_id}"
TOKEN=$(curl --request PUT "http://169.254.169.254/latest/api/token" --header "X-aws-ec2-metadata-token-ttl-seconds: 3600")
REGION=$(curl -s http://169.254.169.254/latest/meta-data/placement/region --header "X-aws-ec2-metadata-token: $TOKEN")
MOUNT_POINT=/var/www/html

mkdir -p ${MOUNT_POINT}
chown ec2-user:ec2-user ${MOUNT_POINT}

echo ${FILE_SYSTEM_ID}.efs."${REGION}".amazonaws.com:/ ${MOUNT_POINT} nfs4 nfsvers=4.1,rsize=1048576,wsize=1048576,hard,timeo=600,retrans=2,_netdev 0 0 >> /etc/fstab

mount -a -t nfs4
mountpoint -q "${MOUNT_POINT}" || { echo "[$(date '+%H:%M:%S')] ERROR: EFS mount failed"; exit 1; }
chmod -R 755 /var/www/html

echo "[$(date '+%H:%M:%S')] EFS created and mounted on ${MOUNT_POINT} at ${FILE_SYSTEM_ID}"

# EBS PARTITIONING AND MOUNTING
    # echo "[$(date '+%H:%M:%S')] Installing lvm2..."
    # dnf install -y lvm2

    # DEV_PREFIX="/dev"
    # ROOT_PART=$(findmnt -no SOURCE /)
    # ROOT_DISK=$(lsblk -no PKNAME "${ROOT_PART}" 2>/dev/null | head -1)
    # [ -z "${ROOT_DISK}" ] && ROOT_DISK=$(basename "${ROOT_PART}")
    # OTHER_DISKS=$(lsblk -ndo NAME | grep -vx "${ROOT_DISK}" || true)
    # COUNT=$(echo "${OTHER_DISKS}" | wc -w)
    # VG_NAME="stack_vg"
    # PARTITIONS=()

    # if [ "${COUNT}" -eq 0 ]; then
    #     echo "[$(date '+%H:%M:%S')] No additional disks found"
    #     echo "Skipping EBS partitioning and mounting..."
    # else
    #     DEVICES=()
    #     for i in ${OTHER_DISKS}; do
    #         DEVICES+=("${DEV_PREFIX}/$i")
    #     done

    #     echo "[$(date '+%H:%M:%S')] EBS Disks/Devices:"
    #     echo "                          ${DEVICES[*]}"

    #     echo "[$(date '+%H:%M:%S')] Partitioning disks..."
    #     for device in "${DEVICES[@]}"; do
    #         PARTITIONS+=("${device}1")

    #         if [ -b "${device}1" ]; then
    #             echo "[$(date '+%H:%M:%S')] ${device}1 already exists, skipping fdisk"
    #             continue
    #         fi

    #         fdisk "${device}" << EOF
    # p
    # n




    # p
    # w
    # EOF
    #     done

    #     partprobe 2>/dev/null || true

    #     echo "[$(date '+%H:%M:%S')] Creating disk labels..."
    #     for p in "${PARTITIONS[@]}"; do
    #         if pvs "${p}" >/dev/null 2>&1; then
    #             echo "[$(date '+%H:%M:%S')] PV ${p} already exists, skipping pvcreate"
    #         else
    #             pvcreate "${p}"
    #         fi
    #     done

    #     echo "[$(date '+%H:%M:%S')] Creating volume group..."
    #     if vgs "${VG_NAME}" >/dev/null 2>&1; then
    #         echo "[$(date '+%H:%M:%S')] VG ${VG_NAME} already exists, skipping vgcreate"
    #     else
    #         vgcreate "${VG_NAME}" "${PARTITIONS[@]}"
    #     fi

    #     echo "[$(date '+%H:%M:%S')] Creating logical volumes..."
    #     for ((i=1; i<=COUNT; i++)); do
    #         lv_name="Lv_u0${i}"
    #         if lvs "${VG_NAME}/${lv_name}" >/dev/null 2>&1; then
    #             echo "[$(date '+%H:%M:%S')] LV ${lv_name} already exists, skipping lvcreate"
    #         else
    #             lvcreate -L 5G -n "${lv_name}" "${VG_NAME}"
    #         fi
    #     done

    #     mapfile -t lv_list < <(lvs --noheadings -o lv_name --select "vg_name=${VG_NAME}" | tr -d ' ')

    #     echo "[$(date '+%H:%M:%S')] Creating ext4 file systems on volumes..."
    #     echo "      ${lv_list[*]}"
    #     for lv in "${lv_list[@]}"; do
    #         dev_path="${DEV_PREFIX}/${VG_NAME}/${lv}"
    #         if blkid "${dev_path}" >/dev/null 2>&1; then
    #             echo "[$(date '+%H:%M:%S')] FS on ${dev_path} already present, skipping mkfs"
    #         else
    #             mkfs.ext4 "${dev_path}"
    #         fi
    #     done

    #     echo "[$(date '+%H:%M:%S')] Creating mount points and mounting volumes..."
    #     for ((i=1; i<=COUNT; i++)); do
    #         mkdir -p /u0${i}
    #         mountpoint -q "/u0${i}" || 
    #         mount ${DEV_PREFIX}/${VG_NAME}/"${lv_list[$((i-1))]}" /u0${i}
    #     done

    #     uuid_list=()
    #     lv_names=()
    #     for lv in "${lv_list[@]}"; do
    #         volume_name="${VG_NAME}-${lv}"
    #         lv_names+=("${volume_name}")

    #         vol_uuid=$(lsblk -no UUID "${DEV_PREFIX}/${VG_NAME}/${lv}" | head -1)
    #         uuid_list+=("${vol_uuid}")
    #     done

    #     echo "[$(date '+%H:%M:%S')] Writing to /etc/fstab for persistence..."
    #     for ((i=1; i<=COUNT; i++)); do
    #         uuid="${uuid_list[$i-1]}"
    #         if [ -z "${uuid}" ]; then
    #             echo "[$(date '+%H:%M:%S')] WARNING: No UUID for /u0$i, skipping fstab entry"
    #             continue
    #         fi
    #         if ! grep -q "${uuid}" /etc/fstab; then
    #             echo "UUID=${uuid}   /u0$i   ext4    defaults,nofail   0   2" >> /etc/fstab
    #         fi
    #     done

    #     echo "[$(date '+%H:%M:%S')] /etc/fstab updated:"
    #         tail -"${COUNT}" /etc/fstab

    #     if ! df -h | grep ${DEV_PREFIX}/mapper/${VG_NAME} 2>&1 | grep /u0; then
    #         echo "[$(date '+%H:%M:%S')] EBS volume mounting using lvm failed. Check logs:"
    #         echo "      /var/log/lamp_dep_script.log"
    #     else
    #         echo "[$(date '+%H:%M:%S')] EBS disks mounted successfully"
    #         lsblk
    #     fi
    # fi





# Start all services


cd ${MOUNT_POINT} || exit

# Download website content from git
if [[ $(ls -A ${MOUNT_POINT}) == *"wp"* ]]; then
    echo "[$(date '+%H:%M:%S')] Website files already loaded on ${MOUNT_POINT}"
    echo "[$(date '+%H:%M:%S')] Skipping this step..."
else
    git_repo="${GIT_REPO}"
    git_branch="${GIT_REPO_BRANCH}"
    echo "[$(date '+%H:%M:%S')] Cannot find website files. Cloning repo to ${MOUNT_POINT}..."
    rm -rf /var/www/html/*
    if ! git clone --branch "${git_branch}" --single-branch "${git_repo}" .; then
        echo "[$(date '+%H:%M:%S')] ERROR: Failed to clone git repository. Check logs for details."
        exit 1
    else
        echo "[$(date '+%H:%M:%S')] Website files loaded successfully from git repository"
    fi
fi

echo "[$(date '+%H:%M:%S')] Ensuring DB user uses mysql_native_password auth..."
mysql -h "${DB_HOST}" -P 3306 -u "${DB_USER}" -p"${DB_PASS}" -e \
  "ALTER USER '${DB_USER}'@'%' IDENTIFIED WITH mysql_native_password BY '${DB_PASS}'; FLUSH PRIVILEGES;" \
  && echo "[$(date '+%H:%M:%S')] Auth plugin updated successfully" \
  || echo "[$(date '+%H:%M:%S')] WARNING: Failed to update auth plugin, continuing"

# Create and edit wp-config
if [[ -f "${MOUNT_POINT}/wp-config.php" ]]; then
    echo "[$(date '+%H:%M:%S')] Config file already has necessary info and secrets"
    echo "[$(date '+%H:%M:%S')] Checking for accuracy..."
    
    sed -i "s/define( 'DB_NAME', .*/define( 'DB_NAME', '${DB_NAME}' );/" ${MOUNT_POINT}/wp-config.php
    sed -i "s/define( 'DB_USER', .*/define( 'DB_USER', '${DB_USER}' );/" ${MOUNT_POINT}/wp-config.php
    sed -i "s/define( 'DB_PASSWORD', .*/define( 'DB_PASSWORD', '${DB_PASS}' );/" ${MOUNT_POINT}/wp-config.php
    sed -i "s/define( 'DB_HOST', .*/define( 'DB_HOST', '${DB_HOST}' );/" ${MOUNT_POINT}/wp-config.php

else
    echo "[$(date '+%H:%M:%S')] Creating and editing wp-config..."

    cp "${MOUNT_POINT}/wp-config-sample.php" "${MOUNT_POINT}/wp-config.php"
    sed -i "s/database_name_here/${DB_NAME}/g" "${MOUNT_POINT}/wp-config.php"
    sed -i "s/username_here/${DB_USER}/g" "${MOUNT_POINT}/wp-config.php"
    sed -i "s/password_here/${DB_PASS}/g" "${MOUNT_POINT}/wp-config.php"
    sed -i "s/localhost/${DB_HOST}/g" "${MOUNT_POINT}/wp-config.php"

    echo "[$(date '+%H:%M:%S')] All fields updated/populated"
fi

if ! grep -q "HTTP_X_FORWARDED_PROTO" "${MOUNT_POINT}/wp-config.php"; then
    sed -i "/^\/\* That's all, stop editing/i \\
if (isset(\$_SERVER['HTTP_X_FORWARDED_PROTO']) \&\& \$_SERVER['HTTP_X_FORWARDED_PROTO'] === 'https') {\\
\$_SERVER['HTTPS'] = 'on';\\
}\\
" "${MOUNT_POINT}/wp-config.php"
fi

sudo tee /var/www/html/.htaccess > /dev/null <<'EOF'
# BEGIN WordPress
<IfModule mod_rewrite.c>
RewriteEngine On
RewriteBase /
RewriteRule ^index\.php$ - [L]
RewriteCond %{REQUEST_FILENAME} !-f
RewriteCond %{REQUEST_FILENAME} !-d
RewriteRule . /index.php [L]
</IfModule>
# END WordPress
EOF
sudo chown apache:apache /var/www/html/.htaccess

export MYSQL_PWD="${DB_PASS}"

siteurl_check=$(mysql -h "${DB_HOST}" -P 3306 \
    -u "${DB_USER}" -p"${MYSQL_PWD}" -D "${DB_NAME}" -s -N \
    -e "SELECT option_value FROM wp_options WHERE option_name in ('siteurl');"
)

home_check=$(mysql -h "${DB_HOST}" -P 3306 \
    -u "${DB_USER}" -p"${MYSQL_PWD}" -D "${DB_NAME}" -s -N \
    -e "SELECT option_value FROM wp_options WHERE option_name in ('home');"
)

[[ ${home_check} == "${siteurl_check}" ]] && echo "DNS info in database: ${home_check}"
echo "Site address: ${SITE_ADDR}"
if [[ ${home_check} == "${SITE_ADDR}" && ${siteurl_check} == "${SITE_ADDR}" ]]; then
    echo "[$(date '+%H:%M:%S')] DNS info is correct in ${DB_HOST}. Skipping..."
else
    echo "[$(date '+%H:%M:%S')] DNS info in ${DB_NAME} and site address do not match"
    echo "[$(date '+%H:%M:%S')] Updating..."
                                                                    # Write update
    mysql -h "$DB_HOST" -P 3306 -u "$DB_USER" -p"${MYSQL_PWD}" << EOF >> /var/log/lamp_db_update.log
use ${DB_NAME};
UPDATE wp_options SET option_value = '${SITE_ADDR}' WHERE option_name = 'siteurl';
UPDATE wp_options SET option_value = '${SITE_ADDR}' WHERE option_name = 'home';
SELECT option_value FROM wp_options WHERE option_name in ('siteurl','home');
EOF

    sed -i '/define.*WP_SITEURL/d' "${MOUNT_POINT}/wp-config.php"
    sed -i '/define.*WP_HOME/d' "${MOUNT_POINT}/wp-config.php"
    sed -i "/That's all, stop editing/i define('WP_SITEURL','${SITE_ADDR}');" "${MOUNT_POINT}/wp-config.php"
    sed -i "/That's all, stop editing/i define('WP_HOME','${SITE_ADDR}');" "${MOUNT_POINT}/wp-config.php"

    echo "[$(date '+%H:%M:%S')] All fields updated."
    cat /var/log/lamp_db_update.log
fi

# Force users to login before seeing blog
cd ${MOUNT_POINT} || exit
wp plugin install wp-force-login --activate --allow-root


# wp user list --field=login --allow-root | grep -q "^mike$" || \
#     wp user create bob bob@email.com --role=contributor --allow-root
# wp user list --field=login --allow-root | grep -q "^enoch$" || \
#     wp user create enoch awsenoch@gmail.com --role=contributor --allow-root

systemctl restart httpd

script_end=$(date '+%H:%M:%S')
echo "=== Ending script at ${script_end} ==="