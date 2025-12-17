"""
Vault OAuth2 integration for Airflow email with Gmail.

This module provides secure OAuth2 credential management using HashiCorp Vault
and automatic token refresh for Gmail SMTP authentication.
"""

import os
import logging
from typing import Dict
import hvac
from google.auth.transport.requests import Request
from google.oauth2.credentials import Credentials
from airflow.utils.email import send_email as airflow_send_email

logger = logging.getLogger(__name__)


class VaultOAuth2Client:
    """Manages OAuth2 credentials from Vault with automatic token refresh."""

    def __init__(self, vault_addr: str = None, vault_token: str = None):
        self.vault_addr = vault_addr or os.getenv('VAULT_ADDR', 'http://vault:8200')
        self.vault_token = vault_token or os.getenv('VAULT_TOKEN')
        self.client = hvac.Client(url=self.vault_addr, token=self.vault_token)
        self._cached_credentials = None

    def get_gmail_credentials(self) -> Dict[str, str]:
        """Retrieve Gmail OAuth2 credentials from Vault."""
        try:
            secret = self.client.secrets.kv.v2.read_secret_version(
                path='airflow/gmail-oauth2',
                mount_point='secret'
            )
            return secret['data']['data']
        except Exception as e:
            logger.error(f"Failed to retrieve Gmail credentials from Vault: {e}")
            raise

    def get_access_token(self) -> str:
        """Get fresh OAuth2 access token (auto-refresh if needed)."""
        creds_data = self.get_gmail_credentials()

        credentials = Credentials(
            token=None,  # Will be refreshed
            refresh_token=creds_data['refresh_token'],
            token_uri='https://oauth2.googleapis.com/token',
            client_id=creds_data['client_id'],
            client_secret=creds_data['client_secret']
        )

        # Refresh to get access token
        credentials.refresh(Request())
        return credentials.token


def send_email_smart(to, subject, html_content, email_provider: str = None):
    """
    Send email using configured provider (MailHog or Gmail).

    Args:
        to: Email recipient(s)
        subject: Email subject
        html_content: HTML email body
        email_provider: Override provider (default: from env EMAIL_PROVIDER)
    """
    provider = email_provider or os.getenv('EMAIL_PROVIDER', 'mailhog')

    if provider == 'gmail':
        # Gmail with OAuth2
        vault_client = VaultOAuth2Client()
        access_token = vault_client.get_access_token()

        # Airflow send_email with OAuth2 token
        # Note: Requires custom SMTP backend or connection config
        airflow_send_email(
            to=to,
            subject=subject,
            html_content=html_content,
            smtp_password=access_token
        )
    else:
        # MailHog (default)
        airflow_send_email(
            to=to,
            subject=subject,
            html_content=html_content
        )
