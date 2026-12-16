FROM python:3.12-slim
WORKDIR /app
COPY app/requirements.txt .
COPY app/wheels/ wheels/
RUN pip install --no-cache-dir --no-index --find-links wheels -r requirements.txt
COPY app/app.py wsgi.py ./
ENV PORT=8000
EXPOSE 8000
CMD ["gunicorn", "wsgi:app"]
