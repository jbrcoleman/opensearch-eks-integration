use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::convert::Infallible;
use warp::Filter;

#[derive(Serialize)]
struct HealthResponse {
    status: String,
    message: String,
    timestamp: String,
}

#[derive(Serialize)]
struct ApiResponse {
    message: String,
    data: HashMap<String, String>,
}

#[tokio::main]
async fn main() {
    println!("🦀 Starting Rust Hello World application on port 3000");

    // GET /
    let hello = warp::path::end()
        .map(|| {
            println!("📥 Request to /");
            warp::reply::html(r#"
            <!DOCTYPE html>
            <html>
            <head>
                <title>🦀 Rust Hello World</title>
                <style>
                    body { font-family: Arial, sans-serif; margin: 40px; text-align: center; }
                    .container { max-width: 600px; margin: 0 auto; }
                    .endpoint { background: #f5f5f5; padding: 15px; margin: 10px; border-radius: 5px; }
                    h1 { color: #ce422b; }
                </style>
            </head>
            <body>
                <div class="container">
                    <h1>🦀 Hello from Rust!</h1>
                    <p>This is a simple Rust web service running in Kubernetes.</p>
                    
                    <h2>Available Endpoints:</h2>
                    <div class="endpoint">
                        <strong>GET /</strong> - This page
                    </div>
                    <div class="endpoint">
                        <strong>GET /health</strong> - Health check
                    </div>
                    <div class="endpoint">
                        <strong>GET /api</strong> - Simple API response
                    </div>
                    
                    <p><em>Logs are being shipped to CloudWatch and OpenSearch! 📊</em></p>
                </div>
            </body>
            </html>
            "#)
        });

    // GET /health
    let health = warp::path("health")
        .map(|| {
            println!("🏥 Health check requested");
            let response = HealthResponse {
                status: "healthy".to_string(),
                message: "Rust service is running!".to_string(),
                timestamp: chrono::Utc::now().to_rfc3339(),
            };
            warp::reply::json(&response)
        });

    // GET /api
    let api = warp::path("api")
        .map(|| {
            println!("🚀 API request received");
            let mut data = HashMap::new();
            data.insert("service".to_string(), "rust-app".to_string());
            data.insert("language".to_string(), "Rust".to_string());
            data.insert("framework".to_string(), "Warp".to_string());
            data.insert("container".to_string(), "Docker".to_string());
            data.insert("orchestrator".to_string(), "Kubernetes".to_string());
            
            let response = ApiResponse {
                message: "Hello from Rust API! 🦀".to_string(),
                data,
            };
            warp::reply::json(&response)
        });

    // Combine routes
    let routes = hello
        .or(health)
        .or(api)
        .with(warp::cors().allow_any_origin());

    println!("🌐 Server starting on http://0.0.0.0:3000");
    println!("📋 Available endpoints:");
    println!("  - GET /        - Hello World page");
    println!("  - GET /health  - Health check");
    println!("  - GET /api     - Simple API");

    // Start background logging task
    tokio::spawn(async {
        let mut counter = 0;
        loop {
            tokio::time::sleep(tokio::time::Duration::from_secs(30)).await;
            counter += 1;
            println!("📊 Background log #{}: Application is healthy and running", counter);
        }
    });

    warp::serve(routes)
        .run(([0, 0, 0, 0], 3000))
        .await;
}

// Simple chrono replacement for timestamp
mod chrono {
    use std::time::{SystemTime, UNIX_EPOCH};
    
    pub struct Utc;
    
    impl Utc {
        pub fn now() -> DateTime {
            DateTime
        }
    }
    
    pub struct DateTime;
    
    impl DateTime {
        pub fn to_rfc3339(&self) -> String {
            let now = SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .unwrap()
                .as_secs();
            format!("2024-01-01T{}:00:00Z", now % 86400 / 3600)
        }
    }
}