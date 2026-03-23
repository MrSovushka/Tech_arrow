# main.py — FastAPI backend для SubTracker
from fastapi import FastAPI, HTTPException, Depends, Header
from fastapi.middleware.cors import CORSMiddleware
import psycopg2, psycopg2.extras
from jose import jwt, JWTError
import bcrypt, os
from datetime import date, datetime, timedelta
from apscheduler.schedulers.background import BackgroundScheduler
from pydantic import BaseModel
from typing import Optional, List, Dict, Any

app = FastAPI(title="SubTracker API")

# CORS для Flutter Web
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

# 🔗 Настройки БД (поменяй пароль!)
DB_URL = "postgresql://postgres:password@localhost/subscriptions_db"
SECRET_KEY = "supersecretkey123"  # В продакшене — через .env!

def get_db():
    """Подключение к PostgreSQL"""
    return psycopg2.connect(DB_URL, cursor_factory=psycopg2.extras.RealDictCursor)

def get_current_user(authorization: str = Header(...)) -> int:
    """Проверка JWT токена"""
    try:
        token = authorization.replace("Bearer ", "")
        payload = jwt.decode(token, SECRET_KEY, algorithms=["HS256"])
        return payload["user_id"]
    except JWTError:
        raise HTTPException(status_code=401, detail="Invalid token")

# ── Pydantic модели ──────────────────────────────────────
class AuthInput(BaseModel):
    email: str
    password: str

class SubInput(BaseModel):
    name: str
    amount: float
    currency: str = "RUB"
    period: str  # "monthly" | "yearly"
    category: str
    next_payment: str  # ISO date string
    notes: Optional[str] = None

class EmailImportInput(BaseModel):
    email_address: str
    password: str
    imap_server: str = "imap.gmail.com"

# ── AUTH: Регистрация / Вход ────────────────────────────
@app.post("/register")
def register(body: AuthInput):
    db = get_db()
    cur = db.cursor()
    hashed = bcrypt.hashpw(body.password.encode(), bcrypt.gensalt()).decode()
    try:
        cur.execute(
            "INSERT INTO users (email, password_hash) VALUES (%s, %s) RETURNING id",
            (body.email, hashed)
        )
        user_id = cur.fetchone()["id"]
        db.commit()
        token = jwt.encode({"user_id": user_id}, SECRET_KEY, algorithm="HS256")
        return {"token": token, "user_id": user_id}
    except psycopg2.IntegrityError:
        db.rollback()
        raise HTTPException(status_code=400, detail="Email already registered")
    finally:
        cur.close(); db.close()

@app.post("/login")
def login(body: AuthInput):
    db = get_db()
    cur = db.cursor()
    cur.execute("SELECT * FROM users WHERE email = %s", (body.email,))
    user = cur.fetchone()
    cur.close(); db.close()
    
    if not user or not bcrypt.checkpw(body.password.encode(), user["password_hash"].encode()):
        raise HTTPException(status_code=401, detail="Invalid credentials")
    
    token = jwt.encode({"user_id": user["id"]}, SECRET_KEY, algorithm="HS256")
    return {"token": token, "user_id": user["id"]}

# ── SUBSCRIPTIONS: CRUD ─────────────────────────────────
@app.get("/subscriptions")
def list_subscriptions(user_id: int = Depends(get_current_user)):
    db = get_db(); cur = db.cursor()
    cur.execute(
        "SELECT * FROM subscriptions WHERE user_id = %s AND is_active = TRUE ORDER BY next_payment",
        (user_id,)
    )
    rows = cur.fetchall(); cur.close(); db.close()
    return rows

@app.post("/subscriptions")
def create_subscription(body: SubInput, user_id: int = Depends(get_current_user)):
    db = get_db(); cur = db.cursor()
    cur.execute("""
        INSERT INTO subscriptions 
        (user_id, name, amount, currency, period, category, next_payment, notes)
        VALUES (%s, %s, %s, %s, %s, %s, %s, %s)
        RETURNING *
    """, (user_id, body.name, body.amount, body.currency, body.period, 
          body.category, body.next_payment, body.notes))
    row = cur.fetchone(); db.commit(); cur.close(); db.close()
    return row

@app.put("/subscriptions/{sub_id}")
def update_subscription(sub_id: int, body: SubInput, user_id: int = Depends(get_current_user)):
    db = get_db(); cur = db.cursor()
    cur.execute("""
        UPDATE subscriptions SET 
            name=%s, amount=%s, currency=%s, period=%s,
            category=%s, next_payment=%s, notes=%s
        WHERE id=%s AND user_id=%s RETURNING *
    """, (body.name, body.amount, body.currency, body.period,
          body.category, body.next_payment, body.notes, sub_id, user_id))
    row = cur.fetchone(); db.commit(); cur.close(); db.close()
    if not row:
        raise HTTPException(status_code=404, detail="Subscription not found")
    return row

@app.delete("/subscriptions/{sub_id}")
def delete_subscription(sub_id: int, user_id: int = Depends(get_current_user)):
    db = get_db(); cur = db.cursor()
    cur.execute(
        "UPDATE subscriptions SET is_active = FALSE WHERE id = %s AND user_id = %s",
        (sub_id, user_id)
    )
    db.commit(); cur.close(); db.close()
    return {"ok": True}

# ── ANALYTICS ───────────────────────────────────────────
@app.get("/analytics")
def get_analytics(user_id: int = Depends(get_current_user)):
    db = get_db(); cur = db.cursor()
    cur.execute(
        "SELECT * FROM subscriptions WHERE user_id = %s AND is_active = TRUE",
        (user_id,)
    )
    subs = cur.fetchall(); cur.close(); db.close()
    
    monthly_total = sum(
        s["amount"] if s["period"] == "monthly" else s["amount"] / 12 
        for s in subs
    )
    
    by_category: Dict[str, float] = {}
    for s in subs:
        amt = s["amount"] if s["period"] == "monthly" else s["amount"] / 12
        by_category[s["category"]] = by_category.get(s["category"], 0) + float(amt)
    
    return {
        "monthly_total": round(monthly_total, 2),
        "yearly_total": round(monthly_total * 12, 2),
        "by_category": by_category,
        "subscriptions_count": len(subs)
    }

# ── EMAIL IMPORT (упрощённый) ───────────────────────────
@app.post("/import/email")
def import_from_email(body: EmailImportInput, user_id: int = Depends(get_current_user)):
    """Парсинг писем с подписками — демо-версия"""
    import imaplib, email, re
    try:
        mail = imaplib.IMAP4_SSL(body.imap_server)
        mail.login(body.email_address, body.password)
        mail.select("inbox")
        
        # Поиск писем по ключевым словам
        _, message_ids = mail.search(None, '(OR SUBJECT "подписка" SUBJECT "списание" SUBJECT "оплата")')
        results = []
        
        for msg_id in message_ids[0].split()[-5:]:  # последние 5
            _, data = mail.fetch(msg_id, "(RFC822)")
            msg = email.message_from_bytes(data[0][1])
            subject = msg.get("Subject", "")
            
            # Извлечение тела письма
            body_text = ""
            if msg.is_multipart():
                for part in msg.walk():
                    if part.get_content_type() == "text/plain":
                        body_text = part.get_payload(decode=True).decode("utf-8", errors="ignore")
                        break
            else:
                body_text = msg.get_payload(decode=True).decode("utf-8", errors="ignore")
            
            # Поиск сумм в рублях
            amounts = re.findall(r'(\d+[\.,]?\d*)\s*руб', body_text + " " + subject)
            if amounts:
                results.append({
                    "subject": subject,
                    "amount": amounts[0].replace(",", "."),
                    "preview": body_text[:100] + "..."
                })
        
        mail.logout()
        return {"found": results}
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Email error: {str(e)}")

# ── CRON: Проверка уведомлений ──────────────────────────
def check_upcoming_payments():
    """Фоновая задача: уведомления за 3 дня до оплаты"""
    db = get_db(); cur = db.cursor()
    threshold = date.today() + timedelta(days=3)
    
    cur.execute("""
        SELECT s.*, u.email FROM subscriptions s
        JOIN users u ON s.user_id = u.id
        WHERE s.next_payment <= %s AND s.is_active = TRUE
    """, (threshold,))
    
    for sub in cur.fetchall():
        cur.execute(
            "INSERT INTO notifications (user_id, subscription_id, message) VALUES (%s, %s, %s)",
            (sub["user_id"], sub["id"], f"⏰ Скоро: {sub['name']} — {sub['amount']} {sub['currency']} ({sub['next_payment']})")
        )
    db.commit(); cur.close(); db.close()
    print(f"[{datetime.now()}] ✅ Проверено уведомлений")

# Запуск планировщика
scheduler = BackgroundScheduler()
scheduler.add_job(check_upcoming_payments, "cron", hour=9, minute=0)
scheduler.start()

# ── Health check ────────────────────────────────────────
@app.get("/")
def root():
    return {"status": "ok", "service": "SubTracker API"}

@app.get("/health")
def health():
    try:
        db = get_db(); cur = db.cursor()
        cur.execute("SELECT 1"); cur.close(); db.close()
        return {"status": "healthy", "database": "connected"}
    except:
        raise HTTPException(status_code=503, detail="Database unavailable")
