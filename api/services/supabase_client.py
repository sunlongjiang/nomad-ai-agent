from typing import Optional
from supabase import create_client, Client, ClientOptions
from api.config import SUPABASE_URL, SUPABASE_KEY

_client: Optional[Client] = None


def get_supabase() -> Client:
    global _client
    if _client is None:
        _client = create_client(
            SUPABASE_URL,
            SUPABASE_KEY,
            options=ClientOptions(postgrest_client_timeout=15),
        )
    return _client
