"""
Test DAG to verify Vault integration with OpenWeather API key.

This DAG demonstrates:
1. Retrieving the OpenWeather API key from Vault
2. Using the key in a task
"""

from datetime import datetime
from airflow import DAG
from airflow.models import Variable
from airflow.operators.python import PythonOperator


def test_vault_openweather_key():
    """
    Retrieve and print the OpenWeather API key from Vault.

    The key is stored in Vault at: secret/variables/openweather_api_key
    Airflow automatically retrieves it via the Vault secrets backend.
    """
    # This will be automatically retrieved from Vault
    api_key = Variable.get("openweather_api_key")

    # Print first and last 4 characters for security
    masked_key = f"{api_key[:4]}...{api_key[-4:]}"
    print(f"✅ Successfully retrieved OpenWeather API key from Vault!")
    print(f"   Masked key: {masked_key}")
    print(f"   Full key length: {len(api_key)} characters")

    return api_key


def simulate_api_call():
    """
    Simulate using the API key in a real API call.

    In a real DAG, you would use this key to make requests to the OpenWeather API.
    """
    api_key = Variable.get("openweather_api_key")

    # Example: How you would use it in a real scenario
    base_url = "https://api.openweathermap.org/data/2.5/weather"
    city = "San Francisco"

    # In a real scenario, you would make the actual API call here
    # For this test, we'll just print what the URL would look like
    api_url = f"{base_url}?q={city}&appid={api_key[:4]}...{api_key[-4:]}"

    print(f"📡 Simulated API call to: {api_url}")
    print(f"   (API key retrieved from Vault)")

    return "Vault integration working!"


with DAG(
    dag_id='test_vault_openweather',
    description='Test Vault integration with OpenWeather API key',
    schedule=None,  # Manual trigger only
    start_date=datetime(2024, 1, 1),
    catchup=False,
    tags=['test', 'vault', 'openweather'],
) as dag:

    # Task 1: Test retrieving the API key from Vault
    test_vault_task = PythonOperator(
        task_id='test_vault_retrieval',
        python_callable=test_vault_openweather_key,
        doc_md="""
        ### Test Vault Integration

        This task retrieves the OpenWeather API key from HashiCorp Vault
        and verifies that the Vault secrets backend is working correctly.

        **Expected Behavior:**
        - The API key should be retrieved from `secret/variables/openweather_api_key`
        - No errors should occur
        - The key should have the correct length
        """,
    )

    # Task 2: Simulate using the API key
    simulate_call_task = PythonOperator(
        task_id='simulate_api_call',
        python_callable=simulate_api_call,
        doc_md="""
        ### Simulate API Call

        This task demonstrates how you would use the API key retrieved
        from Vault in a real API call to OpenWeather.
        """,
    )

    # Task dependencies
    test_vault_task >> simulate_call_task
