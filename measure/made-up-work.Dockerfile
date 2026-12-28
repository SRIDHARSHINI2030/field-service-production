# The script that makes up the work of the company. Build it in the folder "data" of the website's repository.
FROM python:3.13-slim@sha256:8ecf205d1da0963036b80808e1d91b2a92c6eb305ecf9e663b5b4934e33d0f1f
WORKDIR /data
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY generate.py .
USER 1000
CMD ["python", "generate.py"]
