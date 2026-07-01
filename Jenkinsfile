def action

pipeline {
    agent any

    parameters {
        choice(name: 'ACTION', choices: ['apply', 'destroy'], description: 'Terraform action to run')
    }

    environment {
        PATH = "${getTerraformPath()}:${PATH}"
        VERSION = "1.0.${BUILD_NUMBER}"
    }

    stages {

        stage('Determine action') {
            steps {
                
                script {
                    if (params.ACTION.toUpperCase() == 'apply') {
                        action = "DEPLOYING"
                    } else if (params.ACTION.toUpperCase() == 'destroy') {
                        action = "TEARING DOWN"
                    } else {
                        action = "TINKERING..."
                    }
                }
            }
        }

        stage('Terraform Init') {
            steps {
                slackSend (
                    color: '#FFFF00', 
                    message: """
                    --${action}--
                    Job: ${env.JOB_NAME} [${env.BUILD_NUMBER}]
                    Build: (${env.BUILD_URL})
                    """
                )
                sh '''
                cd stack-aut-Blog
                terraform init -upgrade
                '''
            }
        }

        stage('Terraform Plan') {
            steps {
                sh """
                cd stack-aut-Blog
                terraform plan -out=tfplan -input=false ${params.ACTION == 'destroy' ? '-destroy' : ''}
                """
            }
        }

        stage('Terraform Apply') {
            when { expression { params.ACTION == 'apply' } }
            steps {
                sh '''
                cd stack-aut-Blog
                terraform apply -auto-approve tfplan
                terraform output -raw instance_ips
                '''
                script { 
                    def blogUrl = sh(script: 'cd stack-aut-Blog && terraform output -raw blog_url', returnStdout: true).trim()
                    echo "Blog url: ${blogUrl}"

                    slackSend (
                        color: '#36a64f', 
                        message: """
                    --DEPLOYMENT COMPLETE--
                    Job: '${env.JOB_NAME} [${env.BUILD_NUMBER}]' 
                    Build: (${env.BUILD_URL})
                    
                    Blog URL: 
                     ${blogUrl}
                    """
                    )
                }
            }
        }

        stage('Terraform Destroy') {
            when { expression { params.ACTION == 'destroy' } }
            steps {
                sh '''
                cd stack-aut-Blog
                terraform destroy -auto-approve
                '''
                slackSend (
                    color: '#FF0000', 
                    message: """
                --BLOG DESTROYED-- 
                Job: '${env.JOB_NAME} [${env.BUILD_NUMBER}]' 
                Build: (${env.BUILD_URL})
                """
                )
            }
        }
    }
}

def getTerraformPath() {
    def tfHome = tool name: 'terraform-1.10', type: 'terraform'
    return tfHome
}