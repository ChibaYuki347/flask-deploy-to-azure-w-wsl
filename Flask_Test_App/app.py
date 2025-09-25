from flask import Flask

app = Flask(__name__)

@app.route('/')
def hello_world():
    return 'Hello, World! This is a test Flask app for deployment.'

@app.route('/health')
def health():
    return {'status': 'healthy', 'message': 'Flask app is running successfully!'}

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=8000)