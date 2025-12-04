from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
import mysql.connector
import hashlib  # CAMBIADO: Usar hashlib en lugar de bcrypt
import jwt
from datetime import datetime, timedelta

app = FastAPI()

# Configurar CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Configuración BD
DB_CONFIG = {
    'host': 'localhost',
    'user': 'root', 
    'password': '',
    'database': 'paquexpress_db'
}

SECRET_KEY = "clave_secreta_paquexpress"

class UserLogin(BaseModel):
    email: str
    password: str

class DeliveryData(BaseModel):
    paquete_id: int
    agente_id: int
    foto_evidencia: str
    latitud: float
    longitud: float

# Función para crear hash MD5
def md5_hash(password: str) -> str:
    return hashlib.md5(password.encode('utf-8')).hexdigest()

@app.get("/")
def root():
    return {"message": "API Paquexpress FUNCIONANDO CON MD5"}

@app.post("/api/login")
def login(user: UserLogin):
    try:
        conn = mysql.connector.connect(**DB_CONFIG)
        cursor = conn.cursor(dictionary=True)
        
        cursor.execute("SELECT id, nombre, email, password FROM usuarios WHERE email = %s", (user.email,))
        usuario = cursor.fetchone()
        
        if not usuario:
            return {"success": False, "message": "Usuario no encontrado"}
        
        # Generar hash MD5 de la contraseña recibida
        hashed_password = md5_hash(user.password)
        
        # DEBUG: Mostrar información (puedes quitar esto después)
        print(f"DEBUG Login:")
        print(f"  Email: {user.email}")
        print(f"  Password recibida: {user.password}")
        print(f"  Hash generado: {hashed_password}")
        print(f"  Hash en BD: {usuario['password']}")
        
        # Comparar hashes MD5
        if hashed_password == usuario['password']:
            # Generar token JWT
            token = jwt.encode({
                "user_id": usuario['id'],
                "exp": datetime.utcnow() + timedelta(hours=24)
            }, SECRET_KEY, algorithm="HS256")
            
            return {
                "success": True,
                "access_token": token,
                "user_id": usuario['id'],
                "user_name": usuario['nombre']
            }
        else:
            return {"success": False, "message": "Contraseña incorrecta"}
            
    except Exception as e:
        return {"success": False, "message": f"Error: {str(e)}"}
    finally:
        if 'cursor' in locals():
            cursor.close()
        if 'conn' in locals() and conn.is_connected():
            conn.close()

# Endpoint para crear usuarios de prueba
@app.post("/api/create-test-user")
def create_test_user():
    """Crea un usuario de prueba con MD5"""
    try:
        email = "test@paquexpress.com"
        password = "123456"
        nombre = "Usuario Test"
        
        hashed_password = md5_hash(password)
        
        conn = mysql.connector.connect(**DB_CONFIG)
        cursor = conn.cursor()
        
        # Insertar usuario
        cursor.execute(
            "INSERT INTO usuarios (nombre, email, password) VALUES (%s, %s, %s)",
            (nombre, email, hashed_password)
        )
        conn.commit()
        
        return {
            "success": True,
            "message": "Usuario de prueba creado",
            "email": email,
            "password": password,
            "hash_md5": hashed_password
        }
        
    except Exception as e:
        return {"success": False, "message": str(e)}
    finally:
        if 'cursor' in locals():
            cursor.close()
        if 'conn' in locals() and conn.is_connected():
            conn.close()

@app.get("/api/paquetes/{user_id}")
def get_paquetes(user_id: int):
    try:
        conn = mysql.connector.connect(**DB_CONFIG)
        cursor = conn.cursor(dictionary=True)
        
        cursor.execute("SELECT id, id_unico, direccion, estado, latitud, longitud FROM paquetes WHERE agente_id = %s AND estado != 'entregado'", (user_id,))
        paquetes = cursor.fetchall()
        return {"success": True, "paquetes": paquetes}
        
    except Exception as e:
        return {"success": False, "message": str(e)}
    finally:
        if 'cursor' in locals():
            cursor.close()
        if 'conn' in locals() and conn.is_connected():
            conn.close()

@app.post("/api/entregas")
def registrar_entrega(delivery: DeliveryData):
    try:
        conn = mysql.connector.connect(**DB_CONFIG)
        cursor = conn.cursor()
        
        # Insertar entrega
        cursor.execute("""
            INSERT INTO entregas (paquete_id, agente_id, foto_evidencia, latitud, longitud) 
            VALUES (%s, %s, %s, %s, %s)
        """, (delivery.paquete_id, delivery.agente_id, delivery.foto_evidencia, delivery.latitud, delivery.longitud))
        
        # Actualizar estado del paquete
        cursor.execute("UPDATE paquetes SET estado = 'entregado' WHERE id = %s", (delivery.paquete_id,))
        
        conn.commit()
        
        return {"success": True, "message": "Entrega registrada exitosamente"}
        
    except Exception as e:
        return {"success": False, "message": f"Error: {str(e)}"}
    finally:
        if 'cursor' in locals():
            cursor.close()
        if 'conn' in locals() and conn.is_connected():
            conn.close()

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000, reload=True)