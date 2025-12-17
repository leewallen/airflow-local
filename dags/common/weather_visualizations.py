"""
Weather data visualization utilities for Airflow.

This module provides various chart types using multiple visualization libraries:
- matplotlib: Static charts (PNG/SVG)
- plotly: Interactive HTML charts
- seaborn: Statistical visualizations

All charts visualize the past 14 days of weather data from DuckDB.
"""

import os
import logging
from datetime import datetime, timedelta
from typing import Dict, List, Optional
import pandas as pd
import pytz

logger = logging.getLogger(__name__)


def kelvin_to_fahrenheit(kelvin):
    """Convert Kelvin to Fahrenheit."""
    if kelvin is None:
        return None
    celsius = float(kelvin) - 273.15
    return (celsius * 9/5) + 32


def mps_to_mph(mps):
    """Convert meters per second to miles per hour."""
    if mps is None:
        return None
    return float(mps) * 2.237


def prepare_weather_dataframe(weather_data_list: List[Dict]) -> pd.DataFrame:
    """
    Convert weather data list to pandas DataFrame with cleaned/converted values.

    Args:
        weather_data_list: List of weather observation dictionaries

    Returns:
        DataFrame with converted temperatures, wind speeds, and datetime in Pacific timezone
    """
    if not weather_data_list:
        return pd.DataFrame()

    df = pd.DataFrame(weather_data_list)

    # Convert observation_time to datetime with Pacific timezone
    # Data is stored in UTC, convert to America/Los_Angeles (Pacific)
    pacific = pytz.timezone('America/Los_Angeles')
    df['observation_time'] = pd.to_datetime(df['observation_time'])

    # Convert from UTC to Pacific timezone
    if df['observation_time'].dt.tz is None:
        # If naive datetime, assume UTC and convert
        df['observation_time'] = df['observation_time'].dt.tz_localize('UTC').dt.tz_convert(pacific)
    else:
        # If already timezone-aware, just convert
        df['observation_time'] = df['observation_time'].dt.tz_convert(pacific)

    # Convert temperatures from Kelvin to Fahrenheit
    for col in ['temp', 'feels_like', 'temp_min', 'temp_max']:
        if col in df.columns:
            df[f'{col}_f'] = df[col].apply(kelvin_to_fahrenheit)

    # Convert wind speed from m/s to mph
    if 'wind_speed' in df.columns:
        df['wind_speed_mph'] = df['wind_speed'].apply(mps_to_mph)

    # Sort by time (oldest to newest for time series)
    df = df.sort_values('observation_time')

    # Create date column for daily aggregations (using Pacific timezone)
    df['date'] = df['observation_time'].dt.date

    return df


# ============================================================================
# Matplotlib Visualizations (Static PNG/SVG)
# ============================================================================

def create_matplotlib_charts(df: pd.DataFrame, output_dir: str = '/tmp') -> Dict[str, str]:
    """
    Create static charts using matplotlib.

    Charts:
    1. Temperature over time (line chart)
    2. Daily temperature range (min/max)
    3. Humidity and wind speed comparison
    4. Weather conditions distribution (pie chart)

    Args:
        df: Weather data DataFrame
        output_dir: Directory to save chart files

    Returns:
        Dictionary mapping chart names to file paths
    """
    try:
        import matplotlib.pyplot as plt
        import matplotlib.dates as mdates
        from matplotlib.ticker import MaxNLocator
    except ImportError:
        logger.error('matplotlib not installed. Install with: pip install matplotlib')
        return {}

    if df.empty:
        logger.warning('Empty DataFrame, cannot create matplotlib charts')
        return {}

    chart_files = {}

    # Chart 1: Temperature Over Time (Line Chart)
    try:
        fig, ax = plt.subplots(figsize=(12, 6))

        ax.plot(df['observation_time'], df['temp_f'],
                label='Temperature', color='#FF6B6B', linewidth=2)
        ax.plot(df['observation_time'], df['feels_like_f'],
                label='Feels Like', color='#4ECDC4', linewidth=2, linestyle='--')

        ax.set_xlabel('Date (Pacific Time)', fontsize=12, fontweight='bold')
        ax.set_ylabel('Temperature (°F)', fontsize=12, fontweight='bold')
        ax.set_title('14-Day Temperature Trends', fontsize=14, fontweight='bold', pad=20)
        ax.legend(loc='upper left', fontsize=10)
        ax.grid(True, alpha=0.3, linestyle='--')

        # Format x-axis dates
        ax.xaxis.set_major_formatter(mdates.DateFormatter('%m/%d'))
        ax.xaxis.set_major_locator(mdates.DayLocator(interval=2))
        plt.xticks(rotation=45, ha='right')

        # Add data range annotation
        min_temp = df['temp_f'].min()
        max_temp = df['temp_f'].max()
        avg_temp = df['temp_f'].mean()
        ax.text(0.02, 0.98,
                f'Min: {min_temp:.1f}°F | Max: {max_temp:.1f}°F | Avg: {avg_temp:.1f}°F',
                transform=ax.transAxes, fontsize=9, verticalalignment='top',
                bbox=dict(boxstyle='round', facecolor='wheat', alpha=0.5))

        plt.tight_layout()

        filepath = os.path.join(output_dir, 'weather_temp_timeline.png')
        plt.savefig(filepath, dpi=150, bbox_inches='tight')
        plt.close()

        chart_files['temp_timeline'] = filepath
        logger.info(f'Created temperature timeline chart: {filepath}')
    except Exception as e:
        logger.error(f'Error creating temperature timeline chart: {e}')

    # Chart 2: Daily Temperature Range (Bar Chart with Error Bars)
    try:
        daily_stats = df.groupby('date').agg({
            'temp_f': ['min', 'max', 'mean'],
        }).reset_index()
        daily_stats.columns = ['date', 'temp_min', 'temp_max', 'temp_mean']

        fig, ax = plt.subplots(figsize=(12, 6))

        x = range(len(daily_stats))
        width = 0.6

        # Plot bars for daily average with min/max as error bars
        temp_range = daily_stats['temp_max'] - daily_stats['temp_min']
        bars = ax.bar(x, daily_stats['temp_mean'], width,
                      label='Avg Temp', color='#95E1D3', alpha=0.8)

        # Add error bars showing min/max range
        ax.errorbar(x, daily_stats['temp_mean'],
                    yerr=[daily_stats['temp_mean'] - daily_stats['temp_min'],
                          daily_stats['temp_max'] - daily_stats['temp_mean']],
                    fmt='none', ecolor='#34495E', capsize=5, capthick=2, alpha=0.7)

        ax.set_xlabel('Date (Pacific Time)', fontsize=12, fontweight='bold')
        ax.set_ylabel('Temperature (°F)', fontsize=12, fontweight='bold')
        ax.set_title('Daily Temperature Range (14 Days)', fontsize=14, fontweight='bold', pad=20)
        ax.set_xticks(x)
        ax.set_xticklabels([d.strftime('%m/%d') for d in daily_stats['date']],
                           rotation=45, ha='right')
        ax.grid(True, alpha=0.3, linestyle='--', axis='y')

        # Add legend
        ax.legend(['Daily Average (with Min/Max range)'], loc='upper left', fontsize=10)

        plt.tight_layout()

        filepath = os.path.join(output_dir, 'weather_daily_range.png')
        plt.savefig(filepath, dpi=150, bbox_inches='tight')
        plt.close()

        chart_files['daily_range'] = filepath
        logger.info(f'Created daily temperature range chart: {filepath}')
    except Exception as e:
        logger.error(f'Error creating daily range chart: {e}')

    # Chart 3: Humidity and Wind Speed (Dual-Axis Line Chart)
    try:
        fig, ax1 = plt.subplots(figsize=(12, 6))

        color1 = '#3498DB'
        ax1.set_xlabel('Date (Pacific Time)', fontsize=12, fontweight='bold')
        ax1.set_ylabel('Humidity (%)', color=color1, fontsize=12, fontweight='bold')
        ax1.plot(df['observation_time'], df['humidity'],
                 color=color1, linewidth=2, label='Humidity')
        ax1.tick_params(axis='y', labelcolor=color1)
        ax1.grid(True, alpha=0.3, linestyle='--')

        # Create second y-axis for wind speed
        ax2 = ax1.twinx()
        color2 = '#E74C3C'
        ax2.set_ylabel('Wind Speed (mph)', color=color2, fontsize=12, fontweight='bold')
        ax2.plot(df['observation_time'], df['wind_speed_mph'],
                 color=color2, linewidth=2, linestyle='--', label='Wind Speed')
        ax2.tick_params(axis='y', labelcolor=color2)

        # Format x-axis
        ax1.xaxis.set_major_formatter(mdates.DateFormatter('%m/%d'))
        ax1.xaxis.set_major_locator(mdates.DayLocator(interval=2))
        plt.xticks(rotation=45, ha='right')

        ax1.set_title('Humidity & Wind Speed (14 Days)', fontsize=14, fontweight='bold', pad=20)

        # Add combined legend
        lines1, labels1 = ax1.get_legend_handles_labels()
        lines2, labels2 = ax2.get_legend_handles_labels()
        ax1.legend(lines1 + lines2, labels1 + labels2, loc='upper left', fontsize=10)

        plt.tight_layout()

        filepath = os.path.join(output_dir, 'weather_humidity_wind.png')
        plt.savefig(filepath, dpi=150, bbox_inches='tight')
        plt.close()

        chart_files['humidity_wind'] = filepath
        logger.info(f'Created humidity/wind chart: {filepath}')
    except Exception as e:
        logger.error(f'Error creating humidity/wind chart: {e}')

    # Chart 4: Weather Conditions Distribution (Pie Chart)
    try:
        if 'weather_main' in df.columns:
            condition_counts = df['weather_main'].value_counts()

            fig, ax = plt.subplots(figsize=(10, 8))

            colors = ['#FF6B6B', '#4ECDC4', '#45B7D1', '#96CEB4', '#FFEAA7', '#DFE6E9']
            explode = [0.05] * len(condition_counts)  # Slight separation for all slices

            wedges, texts, autotexts = ax.pie(condition_counts.values,
                                               labels=condition_counts.index,
                                               autopct='%1.1f%%',
                                               startangle=90,
                                               colors=colors,
                                               explode=explode,
                                               shadow=True)

            # Enhance text
            for text in texts:
                text.set_fontsize(11)
                text.set_fontweight('bold')
            for autotext in autotexts:
                autotext.set_color('white')
                autotext.set_fontsize(10)
                autotext.set_fontweight('bold')

            ax.set_title('Weather Conditions Distribution (14 Days)',
                        fontsize=14, fontweight='bold', pad=20)

            plt.tight_layout()

            filepath = os.path.join(output_dir, 'weather_conditions_pie.png')
            plt.savefig(filepath, dpi=150, bbox_inches='tight')
            plt.close()

            chart_files['conditions_pie'] = filepath
            logger.info(f'Created weather conditions pie chart: {filepath}')
    except Exception as e:
        logger.error(f'Error creating conditions pie chart: {e}')

    return chart_files


# ============================================================================
# Plotly Visualizations (Interactive HTML)
# ============================================================================

def create_plotly_charts(df: pd.DataFrame, output_dir: str = '/tmp') -> Dict[str, str]:
    """
    Create interactive charts using plotly.

    Charts:
    1. Multi-metric dashboard (temperature, humidity, wind)
    2. Temperature heatmap by day and hour
    3. 3D scatter plot (temp vs humidity vs wind)
    4. Box plot of temperature distribution by day

    Args:
        df: Weather data DataFrame
        output_dir: Directory to save HTML files

    Returns:
        Dictionary mapping chart names to file paths
    """
    try:
        import plotly.graph_objects as go
        from plotly.subplots import make_subplots
        import plotly.express as px
    except ImportError:
        logger.error('plotly not installed. Install with: pip install plotly')
        return {}

    if df.empty:
        logger.warning('Empty DataFrame, cannot create plotly charts')
        return {}

    chart_files = {}

    # Chart 1: Multi-Metric Dashboard
    try:
        fig = make_subplots(
            rows=3, cols=1,
            subplot_titles=('Temperature (°F)', 'Humidity (%)', 'Wind Speed (mph)'),
            vertical_spacing=0.1,
            row_heights=[0.4, 0.3, 0.3]
        )

        # Temperature subplot
        fig.add_trace(
            go.Scatter(x=df['observation_time'], y=df['temp_f'],
                      name='Temperature', line=dict(color='#FF6B6B', width=2),
                      hovertemplate='%{x|%m/%d %H:%M PT}<br>Temp: %{y:.1f}°F<extra></extra>'),
            row=1, col=1
        )
        fig.add_trace(
            go.Scatter(x=df['observation_time'], y=df['feels_like_f'],
                      name='Feels Like', line=dict(color='#4ECDC4', width=2, dash='dash'),
                      hovertemplate='%{x|%m/%d %H:%M PT}<br>Feels: %{y:.1f}°F<extra></extra>'),
            row=1, col=1
        )

        # Humidity subplot
        fig.add_trace(
            go.Scatter(x=df['observation_time'], y=df['humidity'],
                      name='Humidity', line=dict(color='#3498DB', width=2),
                      fill='tozeroy', fillcolor='rgba(52, 152, 219, 0.2)',
                      hovertemplate='%{x|%m/%d %H:%M PT}<br>Humidity: %{y}%<extra></extra>'),
            row=2, col=1
        )

        # Wind Speed subplot
        fig.add_trace(
            go.Scatter(x=df['observation_time'], y=df['wind_speed_mph'],
                      name='Wind Speed', line=dict(color='#E74C3C', width=2),
                      hovertemplate='%{x|%m/%d %H:%M PT}<br>Wind: %{y:.1f} mph<extra></extra>'),
            row=3, col=1
        )

        fig.update_layout(
            title_text='14-Day Weather Metrics Dashboard (Pacific Time)',
            title_font_size=18,
            showlegend=True,
            height=800,
            hovermode='x unified'
        )

        fig.update_xaxes(title_text='Date (Pacific Time)', row=3, col=1)

        filepath = os.path.join(output_dir, 'weather_dashboard.html')
        fig.write_html(filepath)

        chart_files['dashboard'] = filepath
        logger.info(f'Created plotly dashboard: {filepath}')
    except Exception as e:
        logger.error(f'Error creating plotly dashboard: {e}')

    # Chart 2: Temperature Heatmap by Day and Hour
    try:
        # Add hour column
        df_heatmap = df.copy()
        df_heatmap['hour'] = df_heatmap['observation_time'].dt.hour
        df_heatmap['day'] = df_heatmap['observation_time'].dt.strftime('%m/%d')

        # Pivot for heatmap
        heatmap_data = df_heatmap.pivot_table(
            values='temp_f',
            index='hour',
            columns='day',
            aggfunc='mean'
        )

        fig = go.Figure(data=go.Heatmap(
            z=heatmap_data.values,
            x=heatmap_data.columns,
            y=heatmap_data.index,
            colorscale='RdYlBu_r',
            hovertemplate='Day: %{x}<br>Hour: %{y}:00 PT<br>Temp: %{z:.1f}°F<extra></extra>',
            colorbar=dict(title='Temp (°F)')
        ))

        fig.update_layout(
            title='Temperature Heatmap: Hour of Day vs Date (Pacific Time)',
            xaxis_title='Date',
            yaxis_title='Hour of Day (Pacific Time)',
            height=600,
            width=1000
        )

        filepath = os.path.join(output_dir, 'weather_heatmap.html')
        fig.write_html(filepath)

        chart_files['heatmap'] = filepath
        logger.info(f'Created temperature heatmap: {filepath}')
    except Exception as e:
        logger.error(f'Error creating temperature heatmap: {e}')

    # Chart 3: 3D Scatter Plot
    try:
        fig = px.scatter_3d(
            df,
            x='temp_f',
            y='humidity',
            z='wind_speed_mph',
            color='temp_f',
            size='wind_speed_mph',
            hover_data=['observation_time', 'weather_main'],
            labels={
                'temp_f': 'Temperature (°F)',
                'humidity': 'Humidity (%)',
                'wind_speed_mph': 'Wind Speed (mph)'
            },
            title='3D Weather Metrics: Temperature vs Humidity vs Wind Speed (Pacific Time)',
            color_continuous_scale='RdYlBu_r'
        )

        fig.update_layout(
            height=700,
            scene=dict(
                xaxis_title='Temperature (°F)',
                yaxis_title='Humidity (%)',
                zaxis_title='Wind Speed (mph)'
            )
        )

        filepath = os.path.join(output_dir, 'weather_3d_scatter.html')
        fig.write_html(filepath)

        chart_files['3d_scatter'] = filepath
        logger.info(f'Created 3D scatter plot: {filepath}')
    except Exception as e:
        logger.error(f'Error creating 3D scatter plot: {e}')

    # Chart 4: Box Plot of Temperature by Day
    try:
        df_box = df.copy()
        df_box['day'] = df_box['observation_time'].dt.strftime('%m/%d')

        fig = px.box(
            df_box,
            x='day',
            y='temp_f',
            title='Daily Temperature Distribution (14 Days) - Pacific Time',
            labels={'temp_f': 'Temperature (°F)', 'day': 'Date'},
            color_discrete_sequence=['#FF6B6B']
        )

        fig.update_layout(
            height=600,
            showlegend=False,
            xaxis_title='Date (Pacific Time)',
            yaxis_title='Temperature (°F)'
        )

        filepath = os.path.join(output_dir, 'weather_temp_boxplot.html')
        fig.write_html(filepath)

        chart_files['temp_boxplot'] = filepath
        logger.info(f'Created temperature box plot: {filepath}')
    except Exception as e:
        logger.error(f'Error creating temperature box plot: {e}')

    return chart_files


# ============================================================================
# Seaborn Visualizations (Statistical Charts)
# ============================================================================

def create_seaborn_charts(df: pd.DataFrame, output_dir: str = '/tmp') -> Dict[str, str]:
    """
    Create statistical visualizations using seaborn.

    Charts:
    1. Correlation heatmap
    2. Pair plot of key metrics
    3. Distribution plots (temperature, humidity, wind)
    4. Violin plot of temperature by weather condition

    Args:
        df: Weather data DataFrame
        output_dir: Directory to save chart files

    Returns:
        Dictionary mapping chart names to file paths
    """
    try:
        import seaborn as sns
        import matplotlib.pyplot as plt
        sns.set_style('whitegrid')
    except ImportError:
        logger.error('seaborn not installed. Install with: pip install seaborn')
        return {}

    if df.empty:
        logger.warning('Empty DataFrame, cannot create seaborn charts')
        return {}

    chart_files = {}

    # Chart 1: Correlation Heatmap
    try:
        metrics = ['temp_f', 'feels_like_f', 'humidity', 'wind_speed_mph', 'pressure', 'cloudiness']
        corr_data = df[metrics].corr()

        fig, ax = plt.subplots(figsize=(10, 8))

        sns.heatmap(corr_data, annot=True, fmt='.2f', cmap='coolwarm',
                   center=0, square=True, linewidths=1, cbar_kws={"shrink": 0.8},
                   ax=ax)

        ax.set_title('Weather Metrics Correlation Matrix', fontsize=14, fontweight='bold', pad=20)

        plt.tight_layout()

        filepath = os.path.join(output_dir, 'weather_correlation.png')
        plt.savefig(filepath, dpi=150, bbox_inches='tight')
        plt.close()

        chart_files['correlation'] = filepath
        logger.info(f'Created correlation heatmap: {filepath}')
    except Exception as e:
        logger.error(f'Error creating correlation heatmap: {e}')

    # Chart 2: Pair Plot
    try:
        pairplot_df = df[['temp_f', 'humidity', 'wind_speed_mph', 'pressure']].sample(
            n=min(100, len(df)), random_state=42
        )

        g = sns.pairplot(pairplot_df, diag_kind='kde', plot_kws={'alpha': 0.6, 's': 50},
                        corner=True)

        g.fig.suptitle('Weather Metrics Pair Plot', y=1.02, fontsize=14, fontweight='bold')

        filepath = os.path.join(output_dir, 'weather_pairplot.png')
        plt.savefig(filepath, dpi=150, bbox_inches='tight')
        plt.close()

        chart_files['pairplot'] = filepath
        logger.info(f'Created pair plot: {filepath}')
    except Exception as e:
        logger.error(f'Error creating pair plot: {e}')

    # Chart 3: Distribution Plots
    try:
        fig, axes = plt.subplots(2, 2, figsize=(14, 10))

        # Temperature distribution
        sns.histplot(df['temp_f'], kde=True, color='#FF6B6B', ax=axes[0, 0], bins=20)
        axes[0, 0].set_title('Temperature Distribution', fontweight='bold')
        axes[0, 0].set_xlabel('Temperature (°F)')
        axes[0, 0].set_ylabel('Frequency')

        # Humidity distribution
        sns.histplot(df['humidity'], kde=True, color='#3498DB', ax=axes[0, 1], bins=20)
        axes[0, 1].set_title('Humidity Distribution', fontweight='bold')
        axes[0, 1].set_xlabel('Humidity (%)')
        axes[0, 1].set_ylabel('Frequency')

        # Wind speed distribution
        sns.histplot(df['wind_speed_mph'], kde=True, color='#E74C3C', ax=axes[1, 0], bins=20)
        axes[1, 0].set_title('Wind Speed Distribution', fontweight='bold')
        axes[1, 0].set_xlabel('Wind Speed (mph)')
        axes[1, 0].set_ylabel('Frequency')

        # Pressure distribution
        if 'pressure' in df.columns:
            sns.histplot(df['pressure'], kde=True, color='#9B59B6', ax=axes[1, 1], bins=20)
            axes[1, 1].set_title('Pressure Distribution', fontweight='bold')
            axes[1, 1].set_xlabel('Pressure (hPa)')
            axes[1, 1].set_ylabel('Frequency')

        fig.suptitle('Weather Metrics Distributions', fontsize=16, fontweight='bold')
        plt.tight_layout()

        filepath = os.path.join(output_dir, 'weather_distributions.png')
        plt.savefig(filepath, dpi=150, bbox_inches='tight')
        plt.close()

        chart_files['distributions'] = filepath
        logger.info(f'Created distribution plots: {filepath}')
    except Exception as e:
        logger.error(f'Error creating distribution plots: {e}')

    # Chart 4: Violin Plot by Weather Condition
    try:
        if 'weather_main' in df.columns and len(df['weather_main'].unique()) > 1:
            fig, ax = plt.subplots(figsize=(12, 6))

            sns.violinplot(data=df, x='weather_main', y='temp_f',
                          palette='Set2', ax=ax)

            ax.set_title('Temperature Distribution by Weather Condition',
                        fontsize=14, fontweight='bold', pad=20)
            ax.set_xlabel('Weather Condition', fontweight='bold')
            ax.set_ylabel('Temperature (°F)', fontweight='bold')
            plt.xticks(rotation=45, ha='right')

            plt.tight_layout()

            filepath = os.path.join(output_dir, 'weather_violin.png')
            plt.savefig(filepath, dpi=150, bbox_inches='tight')
            plt.close()

            chart_files['violin'] = filepath
            logger.info(f'Created violin plot: {filepath}')
    except Exception as e:
        logger.error(f'Error creating violin plot: {e}')

    return chart_files


# ============================================================================
# Main Visualization Function
# ============================================================================

def generate_all_weather_charts(weather_data_list: List[Dict],
                                output_dir: str = '/tmp',
                                libraries: List[str] = None) -> Dict[str, Dict[str, str]]:
    """
    Generate all weather visualizations using specified libraries.

    Args:
        weather_data_list: List of weather observation dictionaries
        output_dir: Directory to save chart files
        libraries: List of libraries to use ('matplotlib', 'plotly', 'seaborn').
                  If None, uses all available libraries.

    Returns:
        Dictionary with structure: {library_name: {chart_name: filepath}}
    """
    if not weather_data_list:
        logger.warning('No weather data provided for chart generation')
        return {}

    # Prepare DataFrame
    df = prepare_weather_dataframe(weather_data_list)

    if df.empty:
        logger.warning('DataFrame is empty after preparation')
        return {}

    logger.info(f'Prepared DataFrame with {len(df)} observations spanning {df["date"].nunique()} days')

    # Determine which libraries to use
    if libraries is None:
        libraries = ['matplotlib', 'plotly', 'seaborn']

    all_charts = {}

    # Create matplotlib charts
    if 'matplotlib' in libraries:
        logger.info('Generating matplotlib charts...')
        matplotlib_charts = create_matplotlib_charts(df, output_dir)
        if matplotlib_charts:
            all_charts['matplotlib'] = matplotlib_charts
            logger.info(f'Created {len(matplotlib_charts)} matplotlib charts')

    # Create plotly charts
    if 'plotly' in libraries:
        logger.info('Generating plotly charts...')
        plotly_charts = create_plotly_charts(df, output_dir)
        if plotly_charts:
            all_charts['plotly'] = plotly_charts
            logger.info(f'Created {len(plotly_charts)} plotly charts')

    # Create seaborn charts
    if 'seaborn' in libraries:
        logger.info('Generating seaborn charts...')
        seaborn_charts = create_seaborn_charts(df, output_dir)
        if seaborn_charts:
            all_charts['seaborn'] = seaborn_charts
            logger.info(f'Created {len(seaborn_charts)} seaborn charts')

    # Summary
    total_charts = sum(len(charts) for charts in all_charts.values())
    logger.info(f'✓ Generated {total_charts} total charts across {len(all_charts)} libraries')

    return all_charts
