import os
from functools import cached_property

import firebase_admin
from firebase_admin import auth, credentials, firestore
from google.auth.credentials import AnonymousCredentials
from google.cloud.firestore import Client

from .schemas import ErroAdota


class CredencialDemo(credentials.Base):
    def get_credential(self):
        return AnonymousCredentials()


class Firebase:
    def __init__(self):
        self.projeto = os.environ.get("ADOTA_FIREBASE_PROJECT", "demo-adota-facil")
        auth_host = os.environ.get("FIREBASE_AUTH_EMULATOR_HOST")
        firestore_host = os.environ.get("FIRESTORE_EMULATOR_HOST")
        self.demo = self.projeto == "demo-adota-facil"
        if self.demo:
            if not all(
                host and host.startswith(("127.0.0.1:", "localhost:"))
                for host in (auth_host, firestore_host)
            ):
                raise RuntimeError("Inicie Auth e Firestore emuladores locais para demo-adota-facil.")
        elif auth_host or firestore_host or self.projeto != "adota-facil-8c2b9":
            raise RuntimeError("Confirme o projeto Firebase e o ambiente antes de iniciar a API.")

    @cached_property
    def app(self):
        return firebase_admin.initialize_app(
            credential=CredencialDemo() if self.demo else None,
            options={"projectId": self.projeto}, name=f"adota-python-{self.projeto}"
        )

    @cached_property
    def db(self):
        if self.demo:
            return Client(project=self.projeto, credentials=AnonymousCredentials())
        return firestore.client(app=self.app)

    def verificar(self, token):
        try:
            return auth.verify_id_token(token, app=self.app, check_revoked=True)
        except (
            ValueError, auth.InvalidIdTokenError, auth.ExpiredIdTokenError,
            auth.RevokedIdTokenError, auth.UserDisabledError, auth.UserNotFoundError,
        ):
            raise ErroAdota(401, "Sessão inválida.") from None

    def conta(self, uid):
        try:
            return auth.get_user(uid, app=self.app)
        except auth.UserNotFoundError:
            raise ErroAdota(404, "Conta inexistente.") from None

    def contas(self, ids):
        return auth.get_users([auth.UidIdentifier(uid) for uid in ids], app=self.app).users

    def definir_bloqueio(self, uid, bloquear):
        auth.update_user(uid, disabled=bloquear, app=self.app)
        if bloquear:
            auth.revoke_refresh_tokens(uid, app=self.app)

    def excluir_conta(self, uid):
        auth.delete_user(uid, app=self.app)
