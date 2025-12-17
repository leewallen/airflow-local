#!/usr/bin/env python3
"""
Gmail OAuth2 Setup Helper

Guides users through obtaining OAuth2 credentials for Gmail SMTP.
Outputs terraform.tfvars configuration.
"""

from google_auth_oauthlib.flow import InstalledAppFlow

SCOPES = ['https://www.googleapis.com/auth/gmail.send']


def main():
    print("=" * 70)
    print("Gmail OAuth2 Setup for Airflow")
    print("=" * 70)

    print("\nStep 1: Google Cloud Console Setup")
    print("  1. Go to: https://console.cloud.google.com/")
    print("  2. Create a new project or select existing")
    print("  3. Enable Gmail API")
    print("  4. Create OAuth 2.0 credentials (Desktop app)")
    print("  5. Download client_secret.json")

    input("\nPress Enter when you have client_secret.json in the current directory...")

    print("\nStep 2: OAuth2 Flow")
    print("Your browser will open. Log in and grant access to send emails.")

    try:
        flow = InstalledAppFlow.from_client_secrets_file(
            'client_secret.json', SCOPES
        )

        creds = flow.run_local_server(port=0)

        print("\n" + "=" * 70)
        print("SUCCESS! Add these to terraform.tfvars:")
        print("=" * 70)
        print("\nemail_provider = \"gmail\"")
        print(f"gmail_oauth2_client_id = \"{creds.client_id}\"")
        print(f"gmail_oauth2_client_secret = \"{creds.client_secret}\"")
        print(f"gmail_oauth2_refresh_token = \"{creds.refresh_token}\"")
        print("gmail_smtp_user = \"your-email@gmail.com\"  # Replace with your Gmail address")
        print("\n" + "=" * 70)
        print("\nThen run: tofu apply")
        print("=" * 70 + "\n")

    except FileNotFoundError:
        print("\nERROR: client_secret.json not found in current directory.")
        print("Please download it from Google Cloud Console and try again.")
        exit(1)
    except Exception as e:
        print(f"\nERROR: {str(e)}")
        exit(1)


if __name__ == '__main__':
    main()
