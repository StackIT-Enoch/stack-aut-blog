pipeline {
    agent any

    parameters {
        choice(name: 'ACTION', choices: ['apply', 'destroy'], description: 'Terraform action to run')
    }

    environment {
        PATH = "${PATH}:${getTerraformPath()}"
        VERSION = "1.0.${BUILD_NUMBER}"
    }

    stages {

        stage('Terraform Init') {
            when { branch 'STC15-1695_BLOG_CICD_Pipeline_Jenkins_TF' }

            steps {
                slackSend (color: '#FFFF00', message: "STARTING BLOG ${params.ACTION.toUpperCase()}: Job '${env.JOB_NAME} [${env.BUILD_NUMBER}]' (${env.BUILD_URL})")
                sh '''
                terraform init -upgrade
                '''
            }
        }

        stage('Terraform Plan') {
            when {
                changeset "stack-aut-Blog/**"}
            steps {
                sh """
                terraform plan -out=tfplan -input=false ${params.ACTION == 'destroy' ? '-destroy' : ''}
                """
            }
        }

        stage('Terraform Apply') {
            when {
                allOf {
                    branch 'STC15-1695_BLOG_CICD_Pipeline_Jenkins_TF'
                    expression { params.ACTION == 'apply' }
                }
            }
            steps {
                sh '''
                terraform apply -auto-approve tfplan
                '''
                script {
                    def blogUrl = sh(script: 'terraform output -raw blog_url', returnStdout: true).trim()
                    slackSend (color: '#36a64f', message: "BLOG DEPLOYMENT COMPLETE: Job '${env.JOB_NAME} [${env.BUILD_NUMBER}]' (${env.BUILD_URL})\nBlog URL: ${blogUrl}")
                }
            }
        }

        stage('Terraform Destroy') {
            when {
                allOf {
                    branch 'STC15-1695_BLOG_CICD_Pipeline_Jenkins_TF'
                    expression { params.ACTION == 'destroy' }
                }
            }
            steps {
                sh '''
                terraform apply -auto-approve tfplan
                '''
                slackSend (color: '#FF0000', message: "BLOG DESTROYED: Job '${env.JOB_NAME} [${env.BUILD_NUMBER}]' (${env.BUILD_URL})")
            }
        }
    }
}

def getTerraformPath() {
    def tfHome = tool name: 'terraform-14', type: 'terraform'
    return tfHome
}