import os
import re
import oracledb
from dotenv import load_dotenv

load_dotenv()


class DatabaseConnection:
    @staticmethod
    def get_connection():
        return oracledb.connect(
            user=os.getenv("ORACLE_USER", "system"),
            password=os.getenv("ORACLE_PASSWORD", "oracle"),
            dsn=os.getenv("ORACLE_DSN", "localhost:1521/xe"),
        )


def parse_oracle_error(exc: Exception) -> str:
    """Extrae el mensaje limpio de RAISE_APPLICATION_ERROR (-20000..-20999)."""
    msg = str(exc)
    match = re.search(r"ORA-20\d{3}:\s*(.+?)(?:\n|ORA-|$)", msg)
    if match:
        return match.group(1).strip()
    return msg