import os

# Supabase
SUPABASE_URL = os.getenv(
    "SUPABASE_URL",
    "http://sbp-2zeew2s2k8lidw2y.supabase-vpc.opentrust.net",
)
SUPABASE_KEY = os.getenv(
    "SUPABASE_KEY",
    "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.eyJyb2xlIjoiYW5vbiIsInJlZiI6InNicC0yemVldzJzMms4bGlkdzJ5IiwiaXNzIjoic3VwYWJhc2UiLCJpYXQiOjE3NjU5NTc3MzgsImV4cCI6MjA4MTUzMzczOH0.GHR9gkvv0ErZK0oxDBQ2B5RWSwuTmSr6MVNOv02z6XQ",
)

# API Key 认证（MVP: 单个静态 key）
API_KEYS = set(
    filter(None, os.getenv("API_KEYS", "nomad-test-key-2026").split(","))
)

# 会话管理
SESSION_IDLE_TIMEOUT_MIN = int(os.getenv("SESSION_IDLE_TIMEOUT_MIN", "30"))
TRIGGER_COOLDOWN_MIN = int(os.getenv("TRIGGER_COOLDOWN_MIN", "30"))
CONFIRM_WINDOW_SEC = int(os.getenv("CONFIRM_WINDOW_SEC", "5"))
