# Kubernetes Manifests

## 🔒 Security Notice
**No hardcoded values are committed to this repository!**

## 📁 Directory Structure

```
k8s/
├── templates/           # Template files (version controlled)
│   ├── *.template.yaml  # Templates with variables like ${AWS_ACCOUNT_ID}
└── *.yaml              # Generated files (gitignored, not committed)
```

## 🚀 Usage

### Generate Manifests
```bash
# Generate all manifests from templates
./scripts/generate-k8s-manifests.sh
```

### Variables Substituted
- `${AWS_ACCOUNT_ID}` - Auto-detected from AWS CLI
- `${AWS_REGION}` - Configurable (default: us-east-1)
- `${CLUSTER_NAME}` - Configurable (default: opensearch-eks-cluster)
- `${FLUENT_BIT_ROLE_ARN}` - Retrieved from Terraform outputs
- `${CLOUDWATCH_AGENT_ROLE_ARN}` - Retrieved from Terraform outputs  
- `${LOAD_BALANCER_CONTROLLER_ROLE_ARN}` - Retrieved from Terraform outputs

## ⚠️ Important
- **Templates**: Edit files in `templates/` directory
- **Generated files**: Never edit `*.yaml` files directly - they get overwritten
- **Security**: Generated files are gitignored to prevent account ID exposure

## 🔄 Workflow
1. Edit template files in `templates/`
2. Run `./scripts/generate-k8s-manifests.sh` 
3. Deploy with `kubectl apply -f k8s/*.yaml`

Or simply run `./scripts/deploy.sh` which handles all steps automatically.