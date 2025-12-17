# Weather Data Visualization Chart Examples

This document describes all available chart types for visualizing the past 14 days of weather data in the `weather_alerts` DAG.

## Overview

The `create_weather_visualizations` task generates **12 different charts** using three visualization libraries:
- **matplotlib**: 4 static PNG charts
- **plotly**: 4 interactive HTML charts
- **seaborn**: 4 statistical PNG charts

All charts are saved to `/tmp/weather_charts/` when the DAG runs.

---

## Matplotlib Charts (Static PNG)

### 1. Temperature Timeline (`weather_temp_timeline.png`)
**Type**: Line chart
**Description**: Shows temperature and "feels like" temperature over the past 14 days
**Features**:
- Two lines: actual temperature (red) and feels-like temperature (teal)
- Date formatting on x-axis
- Min/Max/Average temperature annotation
- Grid lines for readability

**Use Case**: Track temperature trends and compare actual vs. perceived temperature

---

### 2. Daily Temperature Range (`weather_daily_range.png`)
**Type**: Bar chart with error bars
**Description**: Daily average temperature with min/max range shown as error bars
**Features**:
- Bar height = daily average temperature
- Error bars show full daily temperature range (min to max)
- Color-coded bars for visual clarity
- One bar per day

**Use Case**: See daily temperature variability and identify stable vs. volatile days

---

### 3. Humidity & Wind Speed (`weather_humidity_wind.png`)
**Type**: Dual-axis line chart
**Description**: Humidity percentage (left axis) and wind speed in mph (right axis) over 14 days
**Features**:
- Blue line: humidity (%)
- Red dashed line: wind speed (mph)
- Dual y-axes for different units
- Combined legend

**Use Case**: Correlate humidity levels with wind patterns

---

### 4. Weather Conditions Distribution (`weather_conditions_pie.png`)
**Type**: Pie chart
**Description**: Percentage breakdown of weather conditions (Clear, Clouds, Rain, etc.)
**Features**:
- Color-coded slices for each condition
- Percentage labels on each slice
- Exploded slices for emphasis
- Shadow effect for depth

**Use Case**: Understand overall weather pattern distribution over the period

---

## Plotly Charts (Interactive HTML)

### 5. Multi-Metric Dashboard (`weather_dashboard.html`)
**Type**: Multi-panel interactive dashboard
**Description**: Three stacked time series plots in one view
**Panels**:
1. Temperature (°F) - actual and feels-like
2. Humidity (%) - area chart
3. Wind Speed (mph) - line chart

**Interactive Features**:
- Hover tooltips with exact values
- Zoom in/out on any panel
- Pan left/right through time
- Unified hover mode (vertical line across all panels)

**Use Case**: Comprehensive overview of all weather metrics in one place

---

### 6. Temperature Heatmap (`weather_heatmap.html`)
**Type**: 2D heatmap
**Description**: Temperature by hour of day (y-axis) and date (x-axis)
**Features**:
- Color gradient: blue (cold) → yellow → red (hot)
- Rows = hours (0-23)
- Columns = dates
- Hover shows exact temperature

**Use Case**: Identify daily temperature patterns and peak heating/cooling times

---

### 7. 3D Scatter Plot (`weather_3d_scatter.html`)
**Type**: 3D scatter plot
**Description**: Temperature, humidity, and wind speed in 3D space
**Axes**:
- X: Temperature (°F)
- Y: Humidity (%)
- Z: Wind Speed (mph)

**Interactive Features**:
- Rotate view by dragging
- Point size = wind speed magnitude
- Color gradient based on temperature
- Hover shows all metrics + timestamp

**Use Case**: Explore multivariate relationships between weather metrics

---

### 8. Temperature Box Plot (`weather_temp_boxplot.html`)
**Type**: Box and whisker plot
**Description**: Daily temperature distribution showing quartiles, median, and outliers
**Features**:
- One box per day
- Box shows: min, Q1, median, Q3, max
- Outliers shown as individual points
- Interactive hover for exact values

**Use Case**: Statistical analysis of daily temperature spread and variability

---

## Seaborn Charts (Statistical PNG)

### 9. Correlation Heatmap (`weather_correlation.png`)
**Type**: Correlation matrix heatmap
**Description**: Pearson correlation coefficients between all weather metrics
**Metrics Included**:
- Temperature (°F)
- Feels Like (°F)
- Humidity (%)
- Wind Speed (mph)
- Pressure (hPa)
- Cloudiness (%)

**Features**:
- Color scale: red (negative correlation) → white (no correlation) → blue (positive correlation)
- Numeric correlation values in each cell
- Symmetric matrix

**Use Case**: Discover relationships between weather variables (e.g., does high humidity correlate with low temperature?)

---

### 10. Pair Plot (`weather_pairplot.png`)
**Type**: Matrix of scatter plots
**Description**: Pairwise relationships between key weather metrics
**Features**:
- Lower triangle: scatter plots for each metric pair
- Diagonal: density plots (KDE) for each metric
- Sample of 100 data points for clarity
- Corner plot layout (more compact)

**Use Case**: Visual exploration of all metric combinations simultaneously

---

### 11. Distribution Plots (`weather_distributions.png`)
**Type**: 2x2 grid of histograms with KDE curves
**Description**: Statistical distribution of each weather metric
**Subplots**:
1. Temperature (°F) - red
2. Humidity (%) - blue
3. Wind Speed (mph) - orange
4. Pressure (hPa) - purple

**Features**:
- Histogram bins show frequency
- KDE curve overlays smooth probability density
- Color-coded for easy identification

**Use Case**: Understand the typical range and frequency of each weather metric

---

### 12. Violin Plot by Weather Condition (`weather_violin.png`)
**Type**: Violin plot (distribution + box plot hybrid)
**Description**: Temperature distribution for each weather condition type
**Features**:
- Separate violin for each condition (Clear, Clouds, Rain, etc.)
- Width shows probability density
- Internal box plot shows quartiles
- Symmetric mirrored shape

**Use Case**: Compare temperature distributions across different weather conditions

---

## How to Access Charts

### In the DAG

Charts are automatically generated by the `create_weather_visualizations` task, which runs in parallel with `analyze_weather_alerts`.

Task flow:
```
query_14day_weather
    ├── analyze_weather_alerts → send_unified_alerts
    └── create_weather_visualizations
```

### File Locations

All charts are saved to: `/tmp/weather_charts/`

Matplotlib files:
- `weather_temp_timeline.png`
- `weather_daily_range.png`
- `weather_humidity_wind.png`
- `weather_conditions_pie.png`

Plotly files (open in browser):
- `weather_dashboard.html`
- `weather_heatmap.html`
- `weather_3d_scatter.html`
- `weather_temp_boxplot.html`

Seaborn files:
- `weather_correlation.png`
- `weather_pairplot.png`
- `weather_distributions.png`
- `weather_violin.png`

### Viewing Charts

1. **PNG files**: Copy from container to host:
   ```bash
   docker cp airflow-scheduler:/tmp/weather_charts/weather_temp_timeline.png ./
   ```

2. **HTML files**: Copy and open in browser:
   ```bash
   docker cp airflow-scheduler:/tmp/weather_charts/weather_dashboard.html ./
   open weather_dashboard.html  # macOS
   ```

3. **Check logs**: Chart file paths are logged when the task runs:
   ```bash
   docker logs airflow-scheduler | grep "weather_charts"
   ```

---

## Customization

### Change Chart Library

Edit the task in `weather_alerts_dag.py` to use specific libraries:

```python
all_charts = generate_all_weather_charts(
    weather_data_list=weather_data_list,
    output_dir='/tmp/weather_charts',
    libraries=['matplotlib']  # Only matplotlib charts
    # or: libraries=['plotly', 'seaborn']
)
```

### Change Output Directory

Modify the `output_dir` parameter:

```python
output_dir = '/opt/airflow/charts'  # Custom directory
os.makedirs(output_dir, exist_ok=True)
```

### Extend with Custom Charts

Add new chart functions to [common/weather_visualizations.py](../common/weather_visualizations.py) following the existing patterns.

---

## Dependencies

The following Python packages must be installed:

```txt
matplotlib>=3.7.0
plotly>=5.18.0
seaborn>=0.13.0
pandas>=2.0.0
```

These are listed in `requirements.txt` and installed automatically when rebuilding the Airflow container.

---

## Performance Notes

- **Chart Generation Time**: ~15-30 seconds for all 12 charts
- **File Sizes**:
  - PNG files: ~50-200 KB each
  - HTML files: ~500 KB - 2 MB each
- **Memory Usage**: Peak ~500 MB during generation

The task runs in parallel with other DAG tasks, so it does not block alerts from being sent.

---

## Examples in Action

### Temperature Timeline
Best for: Answering "Has it been getting warmer or cooler?"

### Daily Range Bar Chart
Best for: Answering "Which days had the most temperature fluctuation?"

### 3D Scatter Plot
Best for: Answering "When it's humid, does wind speed increase?"

### Correlation Heatmap
Best for: Answering "Which weather factors move together?"

### Box Plot
Best for: Answering "What's the typical temperature spread each day?"

---

## Troubleshooting

**Charts not generated**:
1. Check task logs: `docker logs airflow-scheduler | grep -A 20 "create_weather_visualizations"`
2. Verify packages installed: `docker exec airflow-scheduler python -c "import matplotlib, plotly, seaborn"`
3. Ensure output directory exists: `docker exec airflow-scheduler ls -la /tmp/weather_charts/`

**Empty charts**:
- Verify there's data in DuckDB for the past 14 days
- Check XCom for `weather_data_14day` key

**Import errors**:
- Reinstall packages: `docker exec airflow-scheduler pip install matplotlib plotly seaborn`
- Restart Airflow: `./restart-airflow.sh`
