FROM python:3.12
ARG INDEX_TOKEN
WORKDIR /app
COPY . .
RUN sh install-private.sh
RUN pip install --no-index --find-links app/wheels -r app/requirements.txt
ENV PORT=8000
EXPOSE 8000
CMD ["gunicorn", "--chdir", "app", "app:app"]
