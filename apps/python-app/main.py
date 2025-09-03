import asyncio
import logging
import random
import uuid
from datetime import datetime
from typing import Dict, Any

import httpx
import structlog
import uvicorn
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import HTMLResponse
from pydantic import BaseModel

# Configure structured logging
structlog.configure(
    processors=[
        structlog.stdlib.filter_by_level,
        structlog.stdlib.add_logger_name,
        structlog.stdlib.add_log_level,
        structlog.stdlib.PositionalArgumentsFormatter(),
        structlog.processors.TimeStamper(fmt="iso"),
        structlog.processors.StackInfoRenderer(),
        structlog.processors.format_exc_info,
        structlog.processors.UnicodeDecoder(),
        structlog.processors.JSONRenderer()
    ],
    context_class=dict,
    logger_factory=structlog.stdlib.LoggerFactory(),
    wrapper_class=structlog.stdlib.BoundLogger,
    cache_logger_on_first_use=True,
)

logger = structlog.get_logger()

app = FastAPI(
    title="Python Application",
    description="A simple Python service for EKS logging demo",
    version="1.0.0"
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

class HealthResponse(BaseModel):
    status: str
    timestamp: datetime
    service: str
    version: str

class ApiResponse(BaseModel):
    id: str
    message: str
    timestamp: datetime
    data: Dict[str, Any]

class ProcessRequest(BaseModel):
    action: str
    payload: Dict[str, Any]

@app.get("/", response_class=HTMLResponse)
async def root():
    logger.info("Root endpoint accessed", endpoint="/")
    html_content = """
    <!DOCTYPE html>
    <html>
    <head>
        <title>Python Application</title>
        <style>
            body { font-family: Arial, sans-serif; margin: 40px; }
            .container { max-width: 600px; margin: 0 auto; }
            .endpoint { background: #f0f8ff; padding: 10px; margin: 10px 0; border-radius: 5px; }
            .python { color: #3776ab; }
        </style>
    </head>
    <body>
        <div class="container">
            <h1 class="python">🐍 Python Application</h1>
            <p>This is a FastAPI service running in Kubernetes.</p>
            
            <h2>Available Endpoints:</h2>
            <div class="endpoint">
                <strong>GET /health</strong> - Health check endpoint
            </div>
            <div class="endpoint">
                <strong>GET /api/status</strong> - Service status
            </div>
            <div class="endpoint">
                <strong>POST /api/process</strong> - Process data
            </div>
            <div class="endpoint">
                <strong>GET /api/external</strong> - External service call (to Rust app)
            </div>
            
            <p><em>All logs are structured JSON and shipped to CloudWatch → OpenSearch.</em></p>
        </div>
    </body>
    </html>
    """
    return HTMLResponse(content=html_content)

@app.get("/health", response_model=HealthResponse)
async def health_check():
    logger.info("Health check requested", endpoint="/health")
    return HealthResponse(
        status="healthy",
        timestamp=datetime.utcnow(),
        service="python-app",
        version="1.0.0"
    )

@app.get("/api/status", response_model=ApiResponse)
async def get_status():
    request_id = str(uuid.uuid4())
    logger.info("Status endpoint called", request_id=request_id, endpoint="/api/status")
    
    return ApiResponse(
        id=request_id,
        message="Python service is running successfully",
        timestamp=datetime.utcnow(),
        data={
            "service": "python-app",
            "environment": "kubernetes",
            "uptime_status": "operational",
            "processed_requests": random.randint(100, 1000)
        }
    )

@app.post("/api/process", response_model=ApiResponse)
async def process_data(request: ProcessRequest):
    request_id = str(uuid.uuid4())
    logger.info(
        "Processing data request",
        request_id=request_id,
        action=request.action,
        payload_keys=list(request.payload.keys()) if request.payload else []
    )
    
    # Simulate some processing time
    await asyncio.sleep(random.uniform(0.1, 0.5))
    
    # Simulate occasional warnings and errors
    if random.random() < 0.2:
        logger.warning(
            "Processing took longer than expected",
            request_id=request_id,
            action=request.action
        )
    
    if random.random() < 0.1:
        logger.error(
            "Error during data processing",
            request_id=request_id,
            action=request.action,
            error_type="processing_error"
        )
        raise HTTPException(status_code=500, detail="Processing failed")
    
    result_data = {
        "action": request.action,
        "processed_at": datetime.utcnow().isoformat(),
        "processor": "python-service",
        "result": "success",
        "items_processed": len(request.payload) if request.payload else 0
    }
    
    logger.info(
        "Data processing completed successfully",
        request_id=request_id,
        items_processed=result_data["items_processed"]
    )
    
    return ApiResponse(
        id=request_id,
        message="Data processed successfully",
        timestamp=datetime.utcnow(),
        data=result_data
    )

@app.get("/api/external", response_model=ApiResponse)
async def call_external_service():
    request_id = str(uuid.uuid4())
    logger.info("Making external service call", request_id=request_id)
    
    try:
        # Try to call the Rust service (assuming it's accessible via service name)
        async with httpx.AsyncClient() as client:
            rust_service_url = "http://rust-app-service:3000/api/data"
            logger.info("Calling Rust service", url=rust_service_url, request_id=request_id)
            
            response = await client.get(rust_service_url, timeout=5.0)
            response.raise_for_status()
            rust_data = response.json()
            
            logger.info(
                "Successfully called Rust service",
                request_id=request_id,
                rust_response_id=rust_data.get("id"),
                status_code=response.status_code
            )
            
            return ApiResponse(
                id=request_id,
                message="Successfully called Rust service",
                timestamp=datetime.utcnow(),
                data={
                    "external_service": "rust-app",
                    "external_response": rust_data,
                    "call_status": "success"
                }
            )
            
    except httpx.RequestError as e:
        logger.error(
            "Failed to connect to Rust service",
            request_id=request_id,
            error=str(e),
            error_type="connection_error"
        )
        return ApiResponse(
            id=request_id,
            message="Failed to connect to external service",
            timestamp=datetime.utcnow(),
            data={
                "external_service": "rust-app",
                "error": str(e),
                "call_status": "failed"
            }
        )
    except httpx.HTTPStatusError as e:
        logger.error(
            "HTTP error from Rust service",
            request_id=request_id,
            status_code=e.response.status_code,
            error_type="http_error"
        )
        return ApiResponse(
            id=request_id,
            message="HTTP error from external service",
            timestamp=datetime.utcnow(),
            data={
                "external_service": "rust-app",
                "status_code": e.response.status_code,
                "call_status": "http_error"
            }
        )

@app.on_event("startup")
async def startup_event():
    logger.info("Python application starting up", service="python-app", version="1.0.0")
    
    # Start background task for periodic logging
    asyncio.create_task(background_logging_task())

async def background_logging_task():
    """Background task that generates periodic logs for demo purposes"""
    while True:
        await asyncio.sleep(45)  # Log every 45 seconds
        
        logger.info("Periodic background task executed", task="background_logging")
        
        # Simulate various log levels
        if random.random() < 0.3:
            logger.warning("Background task detected high memory usage", memory_usage_percent=random.randint(70, 90))
        
        if random.random() < 0.1:
            logger.error("Background task encountered an error", error_type="background_task_error")

if __name__ == "__main__":
    uvicorn.run(
        app,
        host="0.0.0.0",
        port=8000,
        log_config={
            "version": 1,
            "disable_existing_loggers": False,
            "formatters": {
                "default": {
                    "()": "pythonjsonlogger.jsonlogger.JsonFormatter",
                    "format": "%(asctime)s %(name)s %(levelname)s %(message)s"
                },
            },
            "handlers": {
                "default": {
                    "formatter": "default",
                    "class": "logging.StreamHandler",
                    "stream": "ext://sys.stdout",
                },
            },
            "root": {
                "level": "INFO",
                "handlers": ["default"],
            },
        }
    )