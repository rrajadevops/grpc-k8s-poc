FROM python:3.11-slim

WORKDIR /app

# Copy requirements and install dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy proto file and generate gRPC code
COPY helloworld.proto .
RUN python -m grpc_tools.protoc -I. --python_out=. --grpc_python_out=. helloworld.proto

# Copy application code
COPY app.py .

# Expose ports for REST (8080) and gRPC (50051)
EXPOSE 8080 50051

# Run the application
CMD ["python", "app.py"]
