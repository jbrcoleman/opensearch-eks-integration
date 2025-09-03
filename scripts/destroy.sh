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

confirm_destruction() {
    print_warning "This will destroy all resources including:"
    echo "  - EKS cluster and nodes"
    echo "  - OpenSearch domain"
    echo "  - VPC and networking"
    echo "  - CloudWatch log groups"
    echo "  - All applications and data"
    echo ""
    
    read -p "Are you sure you want to continue? (yes/no): " confirm
    
    if [ "$confirm" != "yes" ]; then
        print_status "Destruction cancelled."
        exit 0
    fi
}

cleanup_kubernetes() {
    print_status "Cleaning up Kubernetes resources..."
    
    # Try to configure kubectl (may fail if cluster is already gone)
    aws eks update-kubeconfig --region $AWS_REGION --name $CLUSTER_NAME 2>/dev/null || true
    
    # Delete applications
    kubectl delete -f k8s/rust-app.yaml --ignore-not-found=true 2>/dev/null || true
    kubectl delete -f k8s/python-app.yaml --ignore-not-found=true 2>/dev/null || true
    
    # Delete logging infrastructure
    kubectl delete -f k8s/aws-for-fluent-bit.yaml --ignore-not-found=true 2>/dev/null || true
    kubectl delete -f k8s/cloudwatch-config.yaml --ignore-not-found=true 2>/dev/null || true
    kubectl delete -f k8s/aws-load-balancer-controller.yaml --ignore-not-found=true 2>/dev/null || true
    
    # Wait for load balancers to be deleted
    print_status "Waiting for load balancers to be cleaned up..."
    sleep 30
    
    print_success "Kubernetes resources cleaned up"
}

destroy_infrastructure() {
    print_status "Destroying infrastructure with Terraform..."
    
    cd terraform/
    
    # Destroy infrastructure
    terraform destroy -var="cluster_name=$CLUSTER_NAME" -var="aws_region=$AWS_REGION" -auto-approve
    
    cd ..
    print_success "Infrastructure destroyed successfully"
}

cleanup_docker_images() {
    print_status "Cleaning up Docker images..."
    
    # Remove built images
    docker rmi rust-app:latest 2>/dev/null || true
    docker rmi python-app:latest 2>/dev/null || true
    
    print_success "Docker images cleaned up"
}

verify_cleanup() {
    print_status "Verifying cleanup..."
    
    # Check if any resources remain
    print_status "Checking for remaining EKS clusters..."
    aws eks list-clusters --region $AWS_REGION --query "clusters[?contains(@, '$CLUSTER_NAME')]" --output table
    
    print_status "Checking for remaining OpenSearch domains..."
    aws opensearch list-domain-names --region $AWS_REGION --query "DomainNames[?contains(DomainName, 'eks-logs')]" --output table
    
    print_success "Cleanup verification completed"
}

main() {
    print_status "Starting EKS OpenSearch Integration cleanup..."
    
    confirm_destruction
    cleanup_kubernetes
    destroy_infrastructure
    cleanup_docker_images
    verify_cleanup
    
    print_success "🧹 Cleanup completed successfully!"
    print_status "All resources have been destroyed."
}

# Run main cleanup
main