import grpc
import helloworld_pb2
import helloworld_pb2_grpc
import sys

def run_grpc_client(host='localhost', port=50051, name='World'):
    # Create a channel to the server
    channel = grpc.insecure_channel(f'{host}:{port}')
    
    # Create a stub (client)
    stub = helloworld_pb2_grpc.GreeterStub(channel)
    
    try:
        # Make the call
        print(f"Connecting to gRPC server at {host}:{port}...")
        response = stub.SayHello(helloworld_pb2.HelloRequest(name=name))
        print(f"Response: {response.message}")
        
        # Try the second method
        response2 = stub.SayHelloAgain(helloworld_pb2.HelloRequest(name=name))
        print(f"Response2: {response2.message}")
        
    except grpc.RpcError as e:
        print(f"gRPC Error: {e.code()} - {e.details()}")
    finally:
        channel.close()

if __name__ == '__main__':
    host = sys.argv[1] if len(sys.argv) > 1 else 'localhost'
    port = int(sys.argv[2]) if len(sys.argv) > 2 else 50051
    name = sys.argv[3] if len(sys.argv) > 3 else 'World'
    
    run_grpc_client(host, port, name)
