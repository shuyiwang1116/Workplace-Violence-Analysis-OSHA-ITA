# ==============================================================================
# Capstone Project: Workplace Violence Analysis (RNs vs Security Guards)
# Script: R_script.R
# Purpose: Exploratory Data Analysis (EDA) and Visualization of OSHA ITA Data
# ==============================================================================

# 1. Environment Setup
if (!require("tidyverse")) install.packages("tidyverse")
library(dplyr)
library(readr)
library(ggplot2)
library(scales)

# Note: Assumes 'df' is loaded from SQLite/SAS cleaning stages

# 2. Number of Cases per Year by Occupation
# Filters for primary occupations and summarizes total incident counts [cite: 529-530]
cases_counts <- df %>%
  filter(soc_description %in% c("Security Guards", "Registered Nurses")) %>%
  group_by(year_filing_for, soc_description) %>%
  summarise(number_of_cases = n(), .groups = 'drop')

ggplot(data = cases_counts, aes(x = factor(year_filing_for), y = number_of_cases, fill = soc_description)) +
  geom_bar(stat = "identity", position = position_dodge(width = 0.8)) +
  geom_text(aes(label = number_of_cases), position = position_dodge(width = 0.8), vjust = -0.5, size = 3.5) +
  labs(
    title = "Number of Workplace Violence Cases per Year by Occupation",
    x = "Year",
    y = "Number of Cases", 
    fill = "Occupation"
  ) +
  theme_minimal() +
  theme(
    plot.title = element_text(hjust = 0.5, face = "bold"),
    axis.title.x = element_text(face = "bold"),
    axis.title.y = element_text(face = "bold"),
    legend.position = "bottom"
  ) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.1)))

# 3. Proportion of Severe vs. Non-Severe Cases
# Visualizes the stability of injury proportions using a 100% stacked bar chart 
severity_by_occupation_year <- df %>%
  filter(soc_description %in% c("Security Guards", "Registered Nurses")) %>%
  group_by(year_filing_for, soc_description, severe_30day) %>%
  summarise(counts = n(), .groups = 'drop') %>%
  mutate(severity_label = ifelse(severe_30day == 1, "Severe", "Non-Severe")) 

ggplot(data = severity_by_occupation_year, aes(x = factor(year_filing_for), y = counts, fill = severity_label)) +
  geom_bar(stat = "identity", position = "fill") + 
  facet_wrap(~ soc_description) + 
  labs(
    title = "Proportion of Severe vs. Non-Severe Workplace Violence Cases",
    subtitle = "By Year and Occupation (2023-2024)",
    x = "Year",
    y = "Proportion of Cases",
    fill = "Injury Severity"
  ) +
  scale_y_continuous(labels = scales::percent) + 
  scale_fill_manual(values = c("Severe" = "#DC143C", "Non-Severe" = "#6495ED")) + 
  theme_minimal() +
  theme(
    plot.title = element_text(hjust = 0.5, face = "bold"),
    plot.subtitle = element_text(hjust = 0.5),
    axis.title.x = element_text(face = "bold"),
    axis.title.y = element_text(face = "bold"),
    legend.position = "bottom",
    strip.text = element_text(face = "bold")
  )

# 4. Odds of Severe Injury Comparison (SG vs RN)
# Directly calculates raw odds to support multivariable regression findings 
odds_data <- df %>%
  filter(soc_description %in% c("Security Guards", "Registered Nurses")) %>%
  group_by(year_filing_for, soc_description) %>%
  summarise(
    severe_cases = sum(severe_30day == 1),
    non_severe_cases = sum(severe_30day == 0),
    odds_of_severe_injury = ifelse(non_severe_cases > 0, severe_cases / non_severe_cases, NA),
    .groups = 'drop'
  ) %>%
  filter(!is.na(odds_of_severe_injury)) %>%
  mutate(year = as.factor(year_filing_for))

ggplot(odds_data, aes(x = year, y = odds_of_severe_injury, fill = soc_description)) +
  geom_bar(stat = "identity", position = position_dodge(width = 0.8)) +
  geom_text(aes(label = sprintf("%.2f", odds_of_severe_injury)), 
            position = position_dodge(width = 0.8),
            vjust = -0.5, size = 3.5) + 
  labs(
    title = "Odds of a Reported Severe Injury by Year and Occupation",
    subtitle = "Security Guards vs. Registered Nurses (2023-2024)",
    x = "Year",
    y = "Odds of Severe Injury",
    fill = "Occupation"
  ) +
  scale_fill_manual(values = c("Security Guards" = "#4682B4", "Registered Nurses" = "#FFA07A")) + 
  theme_minimal() + 
  theme(
    plot.title = element_text(hjust = 0.5, face = "bold"),
    plot.subtitle = element_text(hjust = 0.5),
    axis.title.x = element_text(face = "bold"),
    axis.title.y = element_text(face = "bold"),
    legend.position = "bottom"
  ) +
  scale_y_continuous(
    limits = c(0, max(odds_data$odds_of_severe_injury, na.rm = TRUE) * 1.1),
    expand = expansion(mult = c(0, 0.05))
  )