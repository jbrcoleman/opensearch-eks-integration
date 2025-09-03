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

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Configuration
CLUSTER_NAME="opensearch-eks-cluster"
AWS_REGION="us-east-1"

print_status "🔄 Generating Kubernetes manifests from templates..."

# Get AWS Account ID
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
if [ -z "$AWS_ACCOUNT_ID" ]; then
    print_error "Failed to get AWS Account ID. Please ensure AWS CLI is configured."
    exit 1
fi

print_status "Using AWS Account ID: $AWS_ACCOUNT_ID"
print_status "Using Cluster Name: $CLUSTER_NAME"
print_status "Using AWS Region: $AWS_REGION"

# Get role ARNs from Terraform outputs (if available)
if [ -d "terraform" ] && [ -f "terraform/terraform.tfstate" ]; then
    print_status "Getting IAM role ARNs from Terraform outputs..."
    
    cd terraform/
    FLUENT_BIT_ROLE_ARN=$(terraform output -raw fluent_bit_role_arn 2>/dev/null || echo "")
    CLOUDWATCH_AGENT_ROLE_ARN=$(terraform output -raw cloudwatch_agent_role_arn 2>/dev/null || echo "")
    LOAD_BALANCER_CONTROLLER_ROLE_ARN=$(terraform output -raw load_balancer_controller_role_arn 2>/dev/null || echo "")
    cd ..
    
    if [ -n "$FLUENT_BIT_ROLE_ARN" ]; then
        print_status "Found Fluent Bit role: $FLUENT_BIT_ROLE_ARN"
    else
        print_error "Could not get Fluent Bit role ARN from Terraform"
        exit 1
    fi
else
    print_error "Terraform state not found. Please run 'terraform apply' first."
    exit 1
fi

# Function to substitute variables in template
substitute_template() {
    local template_file="$1"
    local output_file="$2"
    
    print_status "Generating $output_file from $template_file"
    
    # Use envsubst to substitute environment variables
    export AWS_ACCOUNT_ID
    export AWS_REGION
    export CLUSTER_NAME
    export FLUENT_BIT_ROLE_ARN
    export CLOUDWATCH_AGENT_ROLE_ARN
    export LOAD_BALANCER_CONTROLLER_ROLE_ARN
    
    envsubst < "$template_file" > "$output_file"
    
    if [ $? -eq 0 ]; then
        print_success "✅ Generated $output_file"
    else
        print_error "❌ Failed to generate $output_file"
        exit 1
    fi
}

# Generate manifests from templates
substitute_template "k8s/templates/aws-for-fluent-bit.template.yaml" "k8s/aws-for-fluent-bit.yaml"
substitute_template "k8s/templates/cloudwatch-config.template.yaml" "k8s/cloudwatch-config.yaml"
substitute_template "k8s/templates/aws-load-balancer-controller.template.yaml" "k8s/aws-load-balancer-controller.yaml"
substitute_template "k8s/templates/rust-app.template.yaml" "k8s/rust-app.yaml"
substitute_template "k8s/templates/python-app.template.yaml" "k8s/python-app.yaml"

print_success "🎉 All Kubernetes manifests generated successfully!"
print_status "📋 Generated files:"
echo "  - k8s/aws-for-fluent-bit.yaml"
echo "  - k8s/cloudwatch-config.yaml"
echo "  - k8s/aws-load-balancer-controller.yaml"
echo "  - k8s/rust-app.yaml"
echo "  - k8s/python-app.yaml"
echo ""
print_status "💡 Templates are stored in k8s/templates/ for future use"