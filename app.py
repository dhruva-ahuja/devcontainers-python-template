from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from data.cache import dict_items

app = FastAPI()

corsmiddleware = CORSMiddleware(
    app,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/")
async def root():
    return {"message": "Hello World"}


@app.get("/items/{item_id}")
async def read_item(item_id: str):
    return {"item_id": dict_items.get(item_id, "Not Found")}
