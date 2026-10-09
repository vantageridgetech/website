import os

# --- Lambda-only secret loading ---------------------------------------------
# ECS resolves SECRET_KEY/ANTHROPIC_API_KEY/ZEPTOMAIL_API_KEY from SSM into
# plain container env vars natively (see infra/modules/ecs-lite's `secrets`
# block) — Terraform itself never reads the decrypted value, only the
# parameter ARN (infra/envs/prod/secrets.tf). Lambda has no equivalent native
# "resolve this env var from SSM at launch" mechanism, so to keep that exact
# same property (secret value never touches Terraform state), this fetches
# the 3 real secrets from SSM directly, via the function's own IAM role, once
# per cold start. It only activates when AWS_LAMBDA_FUNCTION_NAME is set (i.e.
# actually running in Lambda) — local dev, tests, and the existing ECS path
# are completely unaffected, since there `os.getenv` already finds the value.
_IS_LAMBDA = bool(os.getenv("AWS_LAMBDA_FUNCTION_NAME"))
_ssm_cache: dict[str, str] = {}


def _secret(env_var: str, ssm_name_env_var: str) -> str | None:
    """Plain env var first (local/dev/tests, and anything already set);
    otherwise, under Lambda, fetch it from SSM using the parameter name given
    by `ssm_name_env_var` (itself just a non-secret path, safe as a plain env
    var — set by Terraform, see the lambda-site module)."""
    value = os.getenv(env_var)
    if value or not _IS_LAMBDA:
        return value
    param_name = os.getenv(ssm_name_env_var)
    if not param_name:
        return None
    if param_name not in _ssm_cache:
        import boto3  # imported lazily - only ever needed inside Lambda
        client = boto3.client("ssm")
        _ssm_cache[param_name] = client.get_parameter(
            Name=param_name, WithDecryption=True
        )["Parameter"]["Value"]
    return _ssm_cache[param_name]


class BaseConfig:
    SERVICE_NAME = os.getenv("SERVICE_NAME", "vantageridgetech-website")
    APP_ENV = os.getenv("APP_ENV", "local")
    SECRET_KEY = _secret("SECRET_KEY", "SECRET_KEY_SSM_NAME") or "local-dev-only-not-a-real-secret"

    # ZeptoMail (Zoho's transactional email API) — used instead of Mail Lite's mailbox
    # SMTP, which turned out to need account-level access this app shouldn't hold anyway.
    ZEPTOMAIL_API_KEY = _secret("ZEPTOMAIL_API_KEY", "ZEPTOMAIL_API_KEY_SSM_NAME")
    ZEPTOMAIL_API_URL = os.getenv("ZEPTOMAIL_API_URL", "https://api.zeptomail.ca/v1.1/email")
    ZEPTOMAIL_SENDER_EMAIL = os.getenv("ZEPTOMAIL_SENDER_EMAIL", "hello@vantageridgetech.com")
    ZEPTOMAIL_SENDER_NAME = os.getenv("ZEPTOMAIL_SENDER_NAME", "Vantage Ridge Technologies")
    CONTACT_RECIPIENT_EMAIL = os.getenv("CONTACT_RECIPIENT_EMAIL", "hello@vantageridgetech.com")

    ANTHROPIC_API_KEY = _secret("ANTHROPIC_API_KEY", "ANTHROPIC_API_KEY_SSM_NAME")
    CHAT_MODEL = os.getenv("CHAT_MODEL", "claude-sonnet-5")
    CHAT_MAX_TOKENS = int(os.getenv("CHAT_MAX_TOKENS", "500"))

    RATELIMIT_STORAGE_URI = os.getenv("RATELIMIT_STORAGE_URI", "memory://")


class DevConfig(BaseConfig):
    DEBUG = True


class ProdConfig(BaseConfig):
    DEBUG = False


class TestConfig(BaseConfig):
    TESTING = True
    DEBUG = True
    WTF_CSRF_ENABLED = False
    SECRET_KEY = "test-secret-key"
    ANTHROPIC_API_KEY = "test-key"
    ZEPTOMAIL_API_KEY = "test-key"


CONFIG_BY_NAME = {
    "development": DevConfig,
    "production": ProdConfig,
    "testing": TestConfig,
}
