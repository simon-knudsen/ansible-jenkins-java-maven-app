#!/usr/bin/env bash
set -e

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y ansible python3-boto3

chmod 400 /root/ssh-key.pem
chmod 600 /root/.aws/credentials
