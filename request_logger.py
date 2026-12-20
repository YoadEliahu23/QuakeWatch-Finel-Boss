import os
import hmac
import hashlib
import psycopg


def hash_ip(ip):
    pepper = os.environ["HASH_PEPPER"]
    return hmac.new(
        pepper.encode(),
        ip.encode(),
        hashlib.sha256
        ).hexdigest()


def get_db_connection():
    return psycopg.connect(
        host = os.environ["DB_HOST"],
        port = os.environ["DB_PORT"],
        dbname = os.environ["DB_NAME"],
        user = os.environ["DB_USER"],
        password = os.environ["DB_PASSWORD"] 
    )


def log_request(ip, endpoint, method):
    ip_hash = hash_ip(ip)
    with get_db_connection() as conn:
        with conn.cursor() as cur:
            cur.execute(
                """
                INSERT INTO request_logs
                    (ip_hash, endpoint, method)
                VALUES
                    (%s, %s, %s) 
                """,
                (ip_hash, endpoint, method)
            )
