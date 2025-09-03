#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
CLUSTER_NAME="opensearch-eks-cluster"
AWS_REGION="us-east-1"
AWS_ACCOUNT_ID=""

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

check_prerequisites() {
    print_status "Checking prerequisites..."
    
    # Check if required tools are installed
    command -v terraform >/dev/null 2>&1 || { print_error "terraform is required but not installed. Aborting."; exit 1; }
    command -v aws >/dev/null 2>&1 || { print_error "aws CLI is required but not installed. Aborting."; exit 1; }
    command -v kubectl >/dev/null 2>&1 || { print_error "kubectl is required but not installed. Aborting."; exit 1; }
    command -v docker >/dev/null 2>&1 || { print_error "docker is required but not installed. Aborting."; exit 1; }
    
    # Get AWS Account ID
    AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
    if [ -z "$AWS_ACCOUNT_ID" ]; then
        print_error "Failed to get AWS Account ID. Please ensure AWS CLI is configured."
        exit 1
    fi
    
    print_success "Prerequisites check passed. AWS Account ID: $AWS_ACCOUNT_ID"
}

deploy_infrastructure() {
    print_status "Deploying infrastructure with Terraform..."
    
    cd terraform/
    
    # Initialize Terraform
    terraform init
    
    # Plan the deployment
    terraform plan -var="cluster_name=$CLUSTER_NAME" -var="aws_region=$AWS_REGION"
    
    # Apply the configuration
    print_status "Applying Terraform configuration..."
    terraform apply -var="cluster_name=$CLUSTER_NAME" -var="aws_region=$AWS_REGION" -auto-approve
    
    # Get outputs
    terraform output > ../terraform_outputs.txt
    
    cd ..
    print_success "Infrastructure deployed successfully"
}

configure_kubectl() {
    print_status "Configuring kubectl..."
    
    # Update kubeconfig
    aws eks update-kubeconfig --region $AWS_REGION --name $CLUSTER_NAME
    
    # Verify connection
    kubectl get nodes
    
    print_success "kubectl configured successfully"
}

build_and_push_images() {
    print_status "Building and pushing Docker images to ECR..."
    
    # Login to ECR
    aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com
    
    # Create ECR repositories if they don't exist
    aws ecr describe-repositories --repository-names rust-app --region $AWS_REGION 2>/dev/null || \
        aws ecr create-repository --repository-name rust-app --region $AWS_REGION
    
    aws ecr describe-repositories --repository-names python-app --region $AWS_REGION 2>/dev/null || \
        aws ecr create-repository --repository-name python-app --region $AWS_REGION
    
    # Build and push Rust application
    print_status "Building and pushing Rust application..."
    cd apps/rust-app/
    docker build -t rust-app:latest .
    docker tag rust-app:latest $AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/rust-app:latest
    docker push $AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/rust-app:latest
    cd ../../
    
    # Build and push Python application
    print_status "Building and pushing Python application..."
    cd apps/python-app/
    docker build -t python-app:latest .
    docker tag python-app:latest $AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/python-app:latest
    docker push $AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/python-app:latest
    cd ../../
    
    print_success "Docker images built and pushed to ECR successfully"
}

deploy_logging_infrastructure() {
    print_status "Deploying logging infrastructure..."
    
    # Generate K8s manifests from templates
    print_status "Generating Kubernetes manifests from templates..."
    ./scripts/generate-k8s-manifests.sh
    
    # Deploy Fluent Bit
    kubectl apply -f k8s/aws-for-fluent-bit.yaml
    
    # Deploy CloudWatch Agent
    kubectl apply -f k8s/cloudwatch-config.yaml
    
    # Deploy AWS Load Balancer Controller
    kubectl apply -f k8s/aws-load-balancer-controller.yaml
    
    print_success "Logging infrastructure deployed successfully"
}

deploy_applications() {
    print_status "Deploying applications..."
    
    # Manifests are already generated with correct image paths from templates
    
    # Deploy Rust application
    kubectl apply -f k8s/rust-app.yaml
    
    # Deploy Python application
    kubectl apply -f k8s/python-app.yaml
    
    # Wait for deployments to be ready
    print_status "Waiting for applications to be ready..."
    kubectl rollout status deployment/rust-app
    kubectl rollout status deployment/python-app
    
    print_success "Applications deployed successfully"
}

verify_deployment() {
    print_status "Verifying deployment..."
    
    # Check pod status
    print_status "Checking pod status..."
    kubectl get pods -o wide
    
    # Check services
    print_status "Checking services..."
    kubectl get services
    
    # Check ingress
    print_status "Checking ingress..."
    kubectl get ingress
    
    # Check logs
    print_status "Checking application logs..."
    kubectl logs -l app=rust-app --tail=5
    kubectl logs -l app=python-app --tail=5
    
    print_success "Deployment verification completed"
}

show_endpoints() {
    print_status "Getting service endpoints..."
    
    # Get Load Balancer endpoints
    RUST_LB=$(kubectl get ingress rust-app-ingress -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || echo "Not ready")
    PYTHON_LB=$(kubectl get ingress python-app-ingress -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || echo "Not ready")
    
    echo "========================================="
    echo "🚀 DEPLOYMENT COMPLETE!"
    echo "========================================="
    echo ""
    echo "📊 OpenSearch Dashboard:"
    echo "  $(terraform -chdir=terraform output -raw opensearch_dashboard_endpoint 2>/dev/null || echo "Check terraform outputs")"
    echo ""
    echo "🦀 Rust Application:"
    echo "  Load Balancer: http://$RUST_LB"
    echo "  Port Forward: kubectl port-forward service/rust-app-service 3000:3000"
    echo "  Then visit: http://localhost:3000"
    echo ""
    echo "🐍 Python Application:"
    echo "  Load Balancer: http://$PYTHON_LB"
    echo "  Port Forward: kubectl port-forward service/python-app-service 8000:8000"
    echo "  Then visit: http://localhost:8000"
    echo ""
    echo "📋 Useful Commands:"
    echo "  Watch pods: kubectl get pods -w"
    echo "  View logs: kubectl logs -f deployment/rust-app"
    echo "  View logs: kubectl logs -f deployment/python-app"
    echo "  CloudWatch Logs: aws logs describe-log-groups --log-group-name-prefix /aws/containerinsights/$CLUSTER_NAME"
    echo ""
}

cleanup() {
    print_warning "Cleaning up temporary files..."
    rm -f terraform_outputs.txt
    
    # Note: K8s manifests are now generated from templates, no need to restore backups
    print_status "Generated K8s manifests remain available in k8s/ directory"
}

main() {
    print_status "Starting EKS OpenSearch Integration deployment..."
    
    check_prerequisites
    deploy_infrastructure
    configure_kubectl
    build_and_push_images
    deploy_logging_infrastructure
    
    # Wait a bit for logging infrastructure to be ready
    print_status "Waiting for logging infrastructure to be ready..."
    sleep 30
    
    deploy_applications
    verify_deployment
    show_endpoints
    cleanup
    
    print_success "🎉 Deployment completed successfully!"
}

# Handle script termination
trap cleanup EXIT

# Check if running with specific function
if [ "$1" = "cleanup-only" ]; then
    cleanup
    exit 0
fi

# Run main deployment
main