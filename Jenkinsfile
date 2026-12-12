pipeline {
  agent any
  environment {
    ANSIBLE_SERVER = "68.183.43.64"
  }
  stages {
    stage("copy files to ansible server") {
      steps {
        script {
          echo "copying all neccessary files to ansible control node"
          sshagent(['ansible-server-key']) {
            sh "scp -o StrictHostKeyChecking=no ansible/* root@${ANSIBLE_SERVER}:/root"

            withCredentials([sshUserPrivateKey(credentialsId: 'ec2-server-key', keyFileVariable: 'keyfile', usernameVariable: 'user')]) {
              sh 'scp $keyfile root@$ANSIBLE_SERVER:/root/ssh-key.pem'
            }

            // AWS credentials for the aws_ec2 dynamic inventory (boto3) on the control node
            withCredentials([file(credentialsId: 'aws-credentials', variable: 'AWS_CREDS')]) {
              sh 'ssh -o StrictHostKeyChecking=no root@$ANSIBLE_SERVER "mkdir -p /root/.aws && chmod 700 /root/.aws"'
              sh 'scp $AWS_CREDS root@$ANSIBLE_SERVER:/root/.aws/credentials'
            }
          }
        }
      }
    }
    stage ("execute ansible playbook") {
      steps {
        script {
          echo "calling ansible playbook to configure ec2 instances"
          def remote = [:]
          remote.name = "ansible-server"
          remote.host = ANSIBLE_SERVER
          remote.allowAnyHosts = true

          withCredentials([sshUserPrivateKey(credentialsId: 'ansible-server-key', keyFileVariable: 'keyfile', usernameVariable: 'user')]) {
            remote.user = user
            remote.identityFile = keyfile
            sshScript remote: remote, script: "prepare-ansible-server.sh"
            sshCommand remote: remote, command: "ansible-inventory --graph"
            sshCommand remote: remote, command: "ansible-playbook my-playbook.yaml"
          }
        }
      }
    }
  }
}
