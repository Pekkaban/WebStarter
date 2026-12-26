FROM python:3.12-slim-bookworm

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    DJANGO_DB_PATH=/app/data/db.sqlite3

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt \
    && groupadd --gid 10001 webstarter \
    && useradd --uid 10001 --gid 10001 --no-create-home webstarter \
    && install -d -o 10001 -g 10001 /app/data

COPY manage.py ./
COPY myapp myapp/
COPY mysite mysite/
COPY scripts/entrypoint.sh /usr/local/bin/webstarter-entrypoint
RUN chmod 0755 /usr/local/bin/webstarter-entrypoint \
    && DJANGO_SECRET_KEY=build-only python manage.py collectstatic --noinput

USER 10001:10001
EXPOSE 8000
ENTRYPOINT ["/usr/local/bin/webstarter-entrypoint"]
CMD ["gunicorn", "--bind", "0.0.0.0:8000", "--access-logfile", "-", "mysite.wsgi:application"]
