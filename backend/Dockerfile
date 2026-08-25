FROM python:3.12-slim

WORKDIR /app

# Bağımlılıkları önce kopyala (cache layer)
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Uygulama dosyaları
COPY . .

# portfolio.json yoksa boş oluştur (container ilk açılışta hata vermesin)
RUN test -f portfolio.json || echo "[]" > portfolio.json

EXPOSE 8000

CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
