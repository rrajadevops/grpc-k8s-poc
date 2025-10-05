from flask import Flask, jsonify, request
from concurrent import futures
import grpc
from grpc_reflection.v1alpha import reflection  # Add this import
import helloworld_pb2
import helloworld_pb2_grpc
import threading
import os

# Flask REST API
app = Flask(__name__)

@app.route('/')
def home():
    return jsonify({
        'message': 'Hello from REST API!',
        'service': 'gRPC-REST POC',
        'protocol': 'HTTP/REST'
    })

@app.route('/health')
def health():
    return jsonify({'status': 'healthy', 'protocol': 'REST'}), 200

@app.route('/greet/<name>')
def greet(name):
    return jsonify({
        'message': f'Hello, {name}!',
        'protocol': 'REST'
    })

# gRPC Service Implementation
class GreeterServicer(helloworld_pb2_grpc.GreeterServicer):
    def SayHello(self, request, context):
        message = f'Hello, {request.name}! (via gRPC)'
        return helloworld_pb2.HelloReply(message=message)
    
    def SayHelloAgain(self, request, context):
        message = f'Hello again, {request.name}! (via gRPC)'
        return helloworld_pb2.HelloReply(message=message)

def serve_grpc():
    server = grpc.server(futures.ThreadPoolExecutor(max_workers=10))
    helloworld_pb2_grpc.add_GreeterServicer_to_server(GreeterServicer(), server)
    
    # Enable reflection
    SERVICE_NAMES = (
        helloworld_pb2.DESCRIPTOR.services_by_name['Greeter'].full_name,
        reflection.SERVICE_NAME,
    )
    reflection.enable_server_reflection(SERVICE_NAMES, server)
    
    server.add_insecure_port('[::]:50051')
    print("gRPC server starting on port 50051...")
    server.start()
    server.wait_for_termination()

if __name__ == '__main__':
    # Start gRPC server in a separate thread
    grpc_thread = threading.Thread(target=serve_grpc, daemon=True)
    grpc_thread.start()
    
    # Start Flask REST API
    print("REST API starting on port 8080...")
    app.run(host='0.0.0.0', port=8080, debug=False)