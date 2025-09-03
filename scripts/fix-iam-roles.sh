#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_status "🔧 Fixing IAM role ARNs for existing deployment..."

# Get role ARNs from Terraform outputs
cd terraform/
FLUENT_BIT_ROLE_ARN=$(terraform output -raw fluent_bit_role_arn)
CLOUDWATCH_AGENT_ROLE_ARN=$(terraform output -raw cloudwatch_agent_role_arn)  
LOAD_BALANCER_ROLE_ARN=$(terraform output -raw load_balancer_controller_role_arn)
cd ..

print_status "Found IAM roles:"
print_status "  Fluent Bit: $FLUENT_BIT_ROLE_ARN"
print_status "  CloudWatch Agent: $CLOUDWATCH_AGENT_ROLE_ARN"
print_status "  Load Balancer Controller: $LOAD_BALANCER_ROLE_ARN"

# Update Fluent Bit service account
print_status "Updating Fluent Bit service account..."
kubectl annotate serviceaccount fluent-bit -n amazon-cloudwatch eks.amazonaws.com/role-arn="$FLUENT_BIT_ROLE_ARN" --overwrite

# Update CloudWatch Agent service account  
print_status "Updating CloudWatch Agent service account..."
kubectl annotate serviceaccount cloudwatch-agent -n amazon-cloudwatch eks.amazonaws.com/role-arn="$CLOUDWATCH_AGENT_ROLE_ARN" --overwrite

# Update Load Balancer Controller service account
print_status "Updating Load Balancer Controller service account..."
kubectl annotate serviceaccount aws-load-balancer-controller -n kube-system eks.amazonaws.com/role-arn="$LOAD_BALANCER_ROLE_ARN" --overwrite

# Restart Fluent Bit pods to pick up new IAM role
print_status "Restarting Fluent Bit pods..."
kubectl rollout restart daemonset/fluent-bit -n amazon-cloudwatch

# Restart CloudWatch Agent pods
print_status "Restarting CloudWatch Agent pods..."
kubectl rollout restart daemonset/cloudwatch-agent -n amazon-cloudwatch

print_success "✅ IAM roles updated successfully!"
print_status "📊 Checking Fluent Bit logs in 30 seconds..."

sleep 30

print_status "Recent Fluent Bit logs:"
kubectl logs -n amazon-cloudwatch -l k8s-app=fluent-bit --tail=10

print_success "🎉 Fix completed! Logs should now flow to CloudWatch."