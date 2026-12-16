FROM python:3.12-slim
WORKDIR /app
COPY app/requirements.txt .
COPY app/wheels/ wheels/
RUN pip install --no-cache-dir --no-index --find-links wheels -r requirements.txt
COPY app/app.py work.py ./
ENV PORT=8000
EXPOSE 8000
CMD ["gunicorn", "work:app"]
