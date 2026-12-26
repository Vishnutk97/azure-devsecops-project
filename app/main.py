import os
import threading
import uuid

from flask import Flask, jsonify, render_template, request


def create_app():
    app = Flask(__name__)
    app.config["MAX_CONTENT_LENGTH"] = 16 * 1024
    tasks = {}
    lock = threading.Lock()

    @app.after_request
    def headers(response):
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Frame-Options"] = "DENY"
        response.headers["Referrer-Policy"] = "no-referrer"
        response.headers["Content-Security-Policy"] = (
            "default-src 'self'; script-src 'self'; style-src 'self'; "
            "object-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'self'"
        )
        response.headers["Cache-Control"] = "no-store"
        return response

    @app.errorhandler(413)
    def too_large(_):
        return jsonify(error="Request too large"), 413

    @app.get("/")
    def home():
        return render_template("index.html")

    @app.get("/health")
    def health():
        return jsonify(status="ok")

    @app.get("/ready")
    def ready():
        return jsonify(status="ready")

    @app.get("/version")
    def version():
        return jsonify(version=os.getenv("APP_VERSION", "local"))

    @app.get("/environment")
    def environment():
        return jsonify(environment=os.getenv("APP_ENV", "local"))

    @app.get("/api/tasks")
    def list_tasks():
        with lock:
            return jsonify(list(tasks.values()))

    @app.post("/api/tasks")
    def create_task():
        data = request.get_json(silent=True)
        if not isinstance(data, dict):
            return jsonify(error="Expected JSON object"), 400
        title = data.get("title")
        if not isinstance(title, str) or not 1 <= len(title.strip()) <= 200:
            return jsonify(error="Title must contain 1–200 characters"), 400
        task = {"id": str(uuid.uuid4()), "title": title.strip(), "done": False}
        with lock:
            if len(tasks) >= 500:
                return jsonify(error="Task limit reached"), 409
            tasks[task["id"]] = task
        app.logger.info("Task created: %s", task["id"])
        return jsonify(task), 201

    @app.patch("/api/tasks/<task_id>")
    def update_task(task_id):
        data = request.get_json(silent=True)
        if not isinstance(data, dict) or not isinstance(data.get("done"), bool):
            return jsonify(error="Boolean done is required"), 400
        with lock:
            if task_id not in tasks:
                return jsonify(error="Task not found"), 404
            tasks[task_id]["done"] = data["done"]
            return jsonify(tasks[task_id])

    @app.delete("/api/tasks/<task_id>")
    def delete_task(task_id):
        with lock:
            if tasks.pop(task_id, None) is None:
                return jsonify(error="Task not found"), 404
        return "", 204

    return app


app = create_app()
