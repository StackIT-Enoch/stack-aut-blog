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
            when {
                changeset "stack-aut-Blog/**"
            }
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
                    changeset "stack-aut-Blog/**"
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
                    changeset "stack-aut-Blog/**"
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