FROM python:3.12-slim
ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1 PIP_NO_CACHE_DIR=1
WORKDIR /srv
RUN groupadd --gid 10001 app && useradd --uid 10001 --gid app --no-create-home app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app ./app
USER 10001:10001
EXPOSE 8080
CMD ["gunicorn","--bind=0.0.0.0:8080","--workers=1","--threads=4","--worker-tmp-dir=/tmp","--access-logfile=-","--error-logfile=-","app.main:app"]
