FROM python:3.12-slim
WORKDIR /app
COPY app/ .
RUN pip install --no-cache-dir --no-index --find-links wheels -r requirements.txt
ENV PORT=8000
EXPOSE 8000
CMD ["gunicorn", "app:app"]
