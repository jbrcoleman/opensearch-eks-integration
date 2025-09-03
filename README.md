# EKS OpenSearch Integration

A complete solution that deploys an Amazon EKS cluster with Rust and Python applications, automatically shipping all logs to OpenSearch for observability and analysis.

## 🏗️ Architecture

```
┌─────────────┐    ┌─────────────┐    ┌─────────────┐    ┌─────────────┐
│   Rust App  │    │ Python App  │    │   EKS Pods  │    │ System Logs │
│             │    │             │    │             │    │             │
└─────┬───────┘    └─────┬───────┘    └─────┬───────┘    └─────┬───────┘
      │                  │                  │                  │
      └──────────────────┼──────────────────┼──────────────────┘
                         │                  │                   
                    ┌────▼──────────────────▼────┐               
                    │      Fluent Bit            │               
                    │   (Log Collection)         │               
                    └────┬───────────────────────┘               
                         │                                       
                    ┌────▼───────────┐                          
                    │  CloudWatch    │                          
                    │     Logs       │                          
                    └────┬───────────┘                          
                         │                                       
                    ┌────▼───────────┐                          
                    │   OpenSearch   │                          
                    │   + Dashboards │                          
                    └────────────────┘                          
```

## 🚀 Features

- **EKS Cluster**: Production-ready Kubernetes cluster with managed node groups
- **Sample Applications**:
  - **Rust Web Service**: High-performance web service with structured logging
  - **Python FastAPI**: Modern API service with JSON logging
- **Complete Logging Pipeline**:
  - **Fluent Bit**: Efficient log collection and forwarding
  - **CloudWatch Logs**: Centralized log storage and streaming
  - **OpenSearch**: Advanced log analysis and visualization
- **Infrastructure as Code**: Complete Terraform configuration
- **Load Balancing**: AWS Application Load Balancer integration
- **Monitoring**: CloudWatch Container Insights

## 📋 Prerequisites

- AWS CLI configured with appropriate permissions
- Terraform >= 1.0
- kubectl
- Docker
- jq (for testing scripts)

## 🚀 Quick Start

1. **Deploy everything**:
   ```bash
   ./scripts/deploy.sh
   ```

2. **Test the applications**:
   ```bash
   ./scripts/test-apps.sh
   ```

3. **Access the services**:
   - Applications will be accessible via Load Balancers (URLs shown after deployment)
   - OpenSearch Dashboard URL will be displayed
   - Use port-forwarding for local access if needed

4. **Clean up** (when done):
   ```bash
   ./scripts/destroy.sh
   ```

## 🔧 Dynamic Configuration

This project uses **template-based Kubernetes manifests** to avoid hardcoded values:

### **Generate Manifests**:
```bash
./scripts/generate-k8s-manifests.sh
```

### **Template System**:
- **Templates**: `k8s/templates/*.template.yaml` (version controlled)
- **Generated**: `k8s/*.yaml` (auto-generated, gitignored)
- **Variables**: AWS Account ID, Region, Cluster Name, IAM Role ARNs

### **Benefits**:
- ✅ No hardcoded AWS Account IDs
- ✅ Dynamic IAM role ARNs from Terraform
- ✅ Environment-specific configurations  
- ✅ Easy to customize for different deployments

## 📁 Project Structure

```
├── terraform/                 # Infrastructure as Code
│   ├── main.tf               # Main Terraform configuration
│   ├── variables.tf          # Variables
│   ├── outputs.tf            # Outputs
│   ├── vpc.tf                # VPC and networking
│   ├── eks.tf                # EKS cluster configuration
│   ├── opensearch.tf         # OpenSearch domain
│   ├── fluent-bit-iam.tf     # IAM for Fluent Bit
│   ├── cloudwatch-agent-iam.tf  # IAM for CloudWatch Agent
│   └── load-balancer-controller.tf  # Load balancer IAM
├── apps/
│   ├── rust-app/             # Rust web service
│   │   ├── src/main.rs       # Rust application code
│   │   ├── Cargo.toml        # Dependencies
│   │   └── Dockerfile        # Container image
│   └── python-app/           # Python FastAPI service
│       ├── main.py           # Python application code
│       ├── requirements.txt  # Dependencies
│       └── Dockerfile        # Container image
├── k8s/                      # Kubernetes manifests
│   ├── rust-app.yaml         # Rust app deployment
│   ├── python-app.yaml       # Python app deployment
│   ├── aws-for-fluent-bit.yaml      # Log collection
│   ├── cloudwatch-config.yaml       # CloudWatch integration
│   └── aws-load-balancer-controller.yaml  # Load balancer
└── scripts/                  # Automation scripts
    ├── deploy.sh             # Full deployment script
    ├── destroy.sh            # Cleanup script
    └── test-apps.sh          # Application testing
```

## 🔧 Manual Deployment Steps

If you prefer to deploy step by step:

### 1. Deploy Infrastructure
```bash
cd terraform/
terraform init
terraform plan
terraform apply
```

### 2. Configure kubectl
```bash
aws eks update-kubeconfig --region us-east-1 --name opensearch-eks-cluster
```

### 3. Build and Deploy Applications
```bash
# Build images
cd apps/rust-app && docker build -t rust-app:latest .
cd ../python-app && docker build -t python-app:latest .

# Deploy to Kubernetes
kubectl apply -f k8s/
```

### 4. Verify Deployment
```bash
kubectl get pods
kubectl get services
kubectl get ingress
```

## 📊 Monitoring and Observability

### Application Logs
Both applications generate structured logs with different levels:
- **INFO**: Normal operation logs
- **WARN**: Warning conditions (simulated high memory usage)
- **ERROR**: Error conditions (simulated failures)

### Log Flow
1. **Applications** → Log to stdout/stderr
2. **Fluent Bit** → Collects logs from all containers
3. **CloudWatch Logs** → Centralized storage with retention
4. **OpenSearch** → Advanced search, analysis, and dashboards

### Accessing Logs
- **CloudWatch**: AWS Console → CloudWatch → Log groups
- **OpenSearch**: Use the dashboard URL from deployment output
- **kubectl**: `kubectl logs -f deployment/rust-app`

## 🧪 Testing

The test script includes:
- Health checks for both applications
- API endpoint testing
- Inter-service communication
- Light load testing
- Log verification

Run tests:
```bash
./scripts/test-apps.sh
```

## 🔒 Security Features

- **VPC**: Private subnets for worker nodes
- **IAM**: Least-privilege roles with OIDC
- **OpenSearch**: Authentication enabled with master user
- **Encryption**: At-rest and in-transit encryption enabled
- **Network**: Security groups with minimal required access

## 💰 Cost Considerations

This setup includes:
- EKS cluster (~$70/month)
- Worker nodes (t3.medium, ~$30/month each)
- OpenSearch domain (t3.small.search, ~$25/month)
- Application Load Balancer (~$20/month)
- Data transfer and CloudWatch charges

## 🛠️ Customization

### Modify Applications
- Edit `apps/rust-app/src/main.rs` for Rust service
- Edit `apps/python-app/main.py` for Python service
- Rebuild with `docker build`

### Adjust Infrastructure
- Modify `terraform/variables.tf` for different instance types
- Update cluster size, OpenSearch configuration
- Change regions or availability zones

### Configure Logging
- Update `k8s/aws-for-fluent-bit.yaml` for log routing
- Modify retention periods in `terraform/opensearch.tf`
- Add custom log parsing rules

## 🚨 Troubleshooting

### Common Issues
1. **Pods not starting**: Check `kubectl describe pod <pod-name>`
2. **Load balancer not ready**: Wait 5-10 minutes for AWS provisioning
3. **Logs not appearing**: Verify Fluent Bit pods are running
4. **OpenSearch access denied**: Check the master user credentials in outputs

### Debug Commands
```bash
# Check pod status
kubectl get pods -A

# View application logs
kubectl logs -f deployment/rust-app
kubectl logs -f deployment/python-app

# Check Fluent Bit status
kubectl logs -n amazon-cloudwatch -l k8s-app=fluent-bit

# View load balancer status
kubectl describe ingress
```

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🔗 Useful Links

- [Amazon EKS Documentation](https://docs.aws.amazon.com/eks/)
- [OpenSearch Documentation](https://docs.aws.amazon.com/opensearch-service/)
- [Fluent Bit Documentation](https://docs.fluentbit.io/)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/)
- [AWS Load Balancer Controller](https://kubernetes-sigs.github.io/aws-load-balancer-controller/)
