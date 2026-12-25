import matplotlib
matplotlib.use('Agg')  # Force non-GUI backend before any other matplotlib import

import os
import logging
import psycopg
from logging.handlers import RotatingFileHandler
from flask import Flask, request
from dashboard import dashboard_blueprint
from utils import timestamp_to_str  # Import our custom filter
from werkzeug.middleware.proxy_fix import ProxyFix
from request_logger import log_request

def create_app():
    app = Flask(__name__)
    app.wsgi_app = ProxyFix(app.wsgi_app, x_for=1)

    # -------------------------
    # Logging Configuration
    # -------------------------
    if not os.path.exists('logs'):
        os.makedirs('logs')

    error_handler = RotatingFileHandler('logs/error.log', maxBytes=1000000, backupCount=3)
    error_handler.setLevel(logging.ERROR)
    error_formatter = logging.Formatter('%(asctime)s - %(name)s - %(levelname)s - %(message)s')
    error_handler.setFormatter(error_formatter)
    app.logger.addHandler(error_handler)

    ### commented because of the new log request method ###
    # usage_handler = RotatingFileHandler('logs/access.log', maxBytes=1000000, backupCount=3)
    # usage_handler.setLevel(logging.INFO)
    # usage_formatter = logging.Formatter('%(asctime)s - %(message)s')
    # usage_handler.setFormatter(usage_formatter)
    # usage_logger = logging.getLogger('usage')
    # usage_logger.addHandler(usage_handler)
    # usage_logger.setLevel(logging.INFO)

    @app.before_request
    def log_request_info():
        if (request.path in ("/health", "/ping", "/favicon.ico") or (request.path.startswith("/static/"))):
            return
        try:
            log_request(request.remote_addr, request.path, request.method)
        except (psycopg.Error, KeyError):
            app.logger.exception("Failed to store request log")


    # Register our blueprint
    app.register_blueprint(dashboard_blueprint)

    # Register custom Jinja2 filter so templates can use |timestamp_to_str
    app.jinja_env.filters['timestamp_to_str'] = timestamp_to_str

    return app

if __name__ == '__main__':
    app = create_app()
    app.run(host='0.0.0.0')
