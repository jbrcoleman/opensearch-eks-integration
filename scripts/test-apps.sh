#!/bin/bash

# Colors for output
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

print_test() {
    echo -e "${YELLOW}[TEST]${NC} $1"
}

test_rust_app() {
    print_status "Testing Rust application..."
    
    # Port forward in background
    kubectl port-forward service/rust-app-service 3000:3000 &
    PID_RUST=$!
    sleep 5
    
    print_test "Testing Rust health endpoint..."
    curl -s http://localhost:3000/health | jq '.' || echo "Health check response received"
    
    print_test "Testing Rust API endpoint..."
    curl -s http://localhost:3000/api/data | jq '.' || echo "API response received"
    
    print_test "Testing Rust root endpoint..."
    curl -s http://localhost:3000/ | head -5
    
    # Stop port forward
    kill $PID_RUST 2>/dev/null || true
    
    print_success "Rust application tests completed"
}

test_python_app() {
    print_status "Testing Python application..."
    
    # Port forward in background
    kubectl port-forward service/python-app-service 8000:8000 &
    PID_PYTHON=$!
    sleep 5
    
    print_test "Testing Python health endpoint..."
    curl -s http://localhost:8000/health | jq '.' || echo "Health check response received"
    
    print_test "Testing Python status endpoint..."
    curl -s http://localhost:8000/api/status | jq '.' || echo "Status response received"
    
    print_test "Testing Python process endpoint..."
    curl -s -X POST http://localhost:8000/api/process \
        -H "Content-Type: application/json" \
        -d '{"action": "test", "payload": {"key": "value"}}' | jq '.' || echo "Process response received"
    
    print_test "Testing Python external service call..."
    curl -s http://localhost:8000/api/external | jq '.' || echo "External call response received"
    
    # Stop port forward
    kill $PID_PYTHON 2>/dev/null || true
    
    print_success "Python application tests completed"
}

test_inter_service_communication() {
    print_status "Testing inter-service communication..."
    
    # Create a temporary pod to test internal communication
    kubectl run test-pod --image=curlimages/curl:latest --rm -i --restart=Never -- \
        curl -s http://rust-app-service:3000/health
    
    kubectl run test-pod --image=curlimages/curl:latest --rm -i --restart=Never -- \
        curl -s http://python-app-service:8000/health
    
    print_success "Inter-service communication tests completed"
}

check_logs() {
    print_status "Checking application logs..."
    
    print_test "Recent Rust app logs:"
    kubectl logs -l app=rust-app --tail=10
    
    print_test "Recent Python app logs:"
    kubectl logs -l app=python-app --tail=10
    
    print_test "Fluent Bit logs:"
    kubectl logs -n amazon-cloudwatch -l k8s-app=fluent-bit --tail=5
    
    print_success "Log checks completed"
}

load_test() {
    print_status "Running light load test..."
    
    # Port forward for load test
    kubectl port-forward service/rust-app-service 3001:3000 &
    PID_RUST_LOAD=$!
    kubectl port-forward service/python-app-service 8001:8000 &
    PID_PYTHON_LOAD=$!
    sleep 5
    
    print_test "Generating load on Rust app..."
    for i in {1..10}; do
        curl -s http://localhost:3001/api/data > /dev/null &
    done
    
    print_test "Generating load on Python app..."
    for i in {1..10}; do
        curl -s -X POST http://localhost:8001/api/process \
            -H "Content-Type: application/json" \
            -d "{\"action\": \"load-test-$i\", \"payload\": {\"iteration\": $i}}" > /dev/null &
    done
    
    # Wait for requests to complete
    wait
    
    # Stop port forwards
    kill $PID_RUST_LOAD $PID_PYTHON_LOAD 2>/dev/null || true
    
    print_success "Load test completed"
}

main() {
    print_status "Starting application tests..."
    
    # Check if applications are running
    kubectl get pods -l app=rust-app
    kubectl get pods -l app=python-app
    
    test_rust_app
    test_python_app
    test_inter_service_communication
    check_logs
    load_test
    
    print_success "🧪 All tests completed!"
    
    print_status "Applications should now be generating logs that are:"
    echo "  1. Collected by Fluent Bit"
    echo "  2. Sent to CloudWatch Logs"
    echo "  3. Streamed to OpenSearch for analysis"
    
    print_status "Check the OpenSearch dashboard to see the logs and metrics!"
}

# Trap to cleanup background processes
trap 'kill $(jobs -p) 2>/dev/null || true' EXIT

main