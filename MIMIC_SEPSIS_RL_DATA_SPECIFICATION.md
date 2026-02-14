# MIMIC-IV Sepsis Reinforcement Learning Data Specification

## Overview

This document describes three database tables extracted from the MIMIC-IV clinical database for sepsis patient treatment optimization using reinforcement learning. The data models a Markov Decision Process (MDP) where:

- **State (S)**: Patient's clinical condition at each hour (`mimic_sepsis_patient_state`)
- **Action (A)**: Treatment decisions applied at each hour (`mimic_sepsis_patient_action`)
- **Transition**: State at hour `t` + Action at hour `t` → State at hour `t+1`
- **Reward**: Derived from patient outcome (`hospital_expire_flag`) and clinical indicators

All data is aggregated at **1-hour intervals** aligned to clock hours (e.g., 14:00, 15:00, 16:00).

---

## Table Relationships and Temporal Alignment

### Entity Relationship

```
valid_medication_sepsis_id (filter table)
    │
    ├── stay_id ──→ mimic_sepsis_patient_state  (State at time t)
    │                    │
    │                    │  same stay_id + same hour
    │                    │
    └── stay_id ──→ mimic_sepsis_patient_action (Action at time t)
```

### Temporal Sequence (MDP)

```
Hour 0          Hour 1          Hour 2          ...    Hour N
┌─────────┐     ┌─────────┐     ┌─────────┐           ┌─────────┐
│ State_0  │     │ State_1  │     │ State_2  │           │ State_N  │
│          │     │          │     │          │           │          │
│ Action_0 │────→│ Action_1 │────→│ Action_2 │────→ ... │ Action_N │
└─────────┘     └─────────┘     └─────────┘           └─────────┘
```

### How to Join State and Action

```sql
SELECT 
    s.*, 
    a.norepinephrine, a.epinephrine, a.phenylephrine,
    a.dopamine, a.vasopressin, a.angiotensin,
    a.norepinephrine_equivalent, a.fluid_input, a.is_on_vasopressor
FROM mimic_sepsis_patient_state s
INNER JOIN mimic_sepsis_patient_action a
    ON s.stay_id = a.stay_id 
    AND s.state_hour = a.action_hour
WHERE s.stay_id IN (SELECT stay_id FROM valid_medication_sepsis_id)
ORDER BY s.stay_id, s.state_hour;
```

### Time Alignment Rules

- Both tables use `icu_intime` (ICU admission time) from `Derived.icustay_detail` as the reference point
- `icu_intime` is floored to the nearest clock hour: e.g., `04:20:05` → `04:00:00`
- Hour 0 = floored `icu_intime`, Hour 1 = floored `icu_intime` + 1 hour, etc.
- `state_hour` in state table = `action_hour` in action table for the same time point
- `state_time` in state table = `action_time` in action table for the same time point

---

## Table 1: mimic_sepsis_patient_state (Patient State)

Represents the patient's observable clinical condition at each hour during their ICU stay. This is the **state** in the RL framework.

### Primary Key
`(subject_id, stay_id, state_hour)`

### Fields

#### Patient Identifiers

| Field | Type | Description |
|-------|------|-------------|
| `subject_id` | INT | Unique patient identifier. One patient may have multiple ICU stays. |
| `stay_id` | INT | Unique ICU stay identifier. This is the primary key for tracking one continuous ICU episode. |
| `hadm_id` | INT | Hospital admission identifier. One hospital admission may contain multiple ICU stays. |

#### Time Fields

| Field | Type | Description |
|-------|------|-------------|
| `state_hour` | INT | Hour index since ICU admission (0-based). Hour 0 = first hour in ICU. Used to align with `action_hour` in the action table. |
| `state_time` | DATETIME | Absolute timestamp of this hour (clock-aligned). E.g., `2131-01-11 04:00:00`. |

#### Demographics (Static per stay)

| Field | Type | Unit | Description |
|-------|------|------|-------------|
| `age` | FLOAT | years | Patient age at ICU admission. Range: 18-91 (ages >89 are capped at 91 in MIMIC-IV for de-identification). |
| `gender` | VARCHAR | - | Patient sex. Values: `'M'` (male), `'F'` (female). |

#### Vital Signs (Hourly average)

| Field | Type | Unit | Normal Range | Description |
|-------|------|------|-------------|-------------|
| `heart_rate` | FLOAT | beats/min | 60-100 | Heart rate. Tachycardia (>100) may indicate septic shock, hypovolemia, or pain. |
| `systolic_bp` | FLOAT | mmHg | 90-140 | Systolic blood pressure. <90 mmHg is a criterion for septic shock. |
| `diastolic_bp` | FLOAT | mmHg | 60-90 | Diastolic blood pressure. |
| `mean_bp` | FLOAT | mmHg | 65-110 | Mean arterial pressure (MAP). MAP <65 mmHg is a key threshold for vasopressor initiation in sepsis guidelines. |
| `respiratory_rate` | FLOAT | breaths/min | 12-20 | Respiratory rate. >22 is a qSOFA criterion. |
| `temperature` | FLOAT | Celsius | 36.0-38.0 | Body temperature. Fever (>38.3) or hypothermia (<36.0) are SIRS criteria. |
| `spo2` | FLOAT | % | 95-100 | Peripheral oxygen saturation. <90% indicates significant hypoxemia. |

#### Blood Gas Analysis (Hourly average)

| Field | Type | Unit | Normal Range | Description |
|-------|------|------|-------------|-------------|
| `ph` | FLOAT | - | 7.35-7.45 | Arterial blood pH. <7.35 = acidosis (common in severe sepsis). |
| `pao2` | FLOAT | mmHg | 80-100 | Partial pressure of arterial oxygen. Indicates oxygenation status. |
| `paco2` | FLOAT | mmHg | 35-45 | Partial pressure of arterial CO2. Indicates ventilation status. |
| `fio2` | FLOAT | % | 21-100 | Fraction of inspired oxygen. Higher values indicate more respiratory support. |
| `pao2_fio2_ratio` | FLOAT | - | >300 | PaO2/FiO2 ratio (P/F ratio). <300 = ALI, <200 = ARDS. Key indicator of lung function. |
| `lactate` | FLOAT | mmol/L | 0.5-2.0 | Blood lactate level. >2 mmol/L with hypotension defines septic shock (Sepsis-3). >4 mmol/L indicates severe tissue hypoperfusion. |

#### Complete Blood Count (Hourly average)

| Field | Type | Unit | Normal Range | Description |
|-------|------|------|-------------|-------------|
| `wbc` | FLOAT | K/uL | 4.5-11.0 | White blood cell count. Leukocytosis (>12) or leukopenia (<4) are SIRS criteria. |
| `hemoglobin` | FLOAT | g/dL | 12-17 | Hemoglobin level. Low values may require transfusion. |
| `platelet` | FLOAT | K/uL | 150-400 | Platelet count. <100 K/uL contributes to SOFA coagulation score. Thrombocytopenia is common in sepsis. |

#### Chemistry Panel (Hourly average)

| Field | Type | Unit | Normal Range | Description |
|-------|------|------|-------------|-------------|
| `sodium` | FLOAT | mEq/L | 136-145 | Serum sodium. Dysnatremia is common in critically ill patients. |
| `potassium` | FLOAT | mEq/L | 3.5-5.0 | Serum potassium. Hypo/hyperkalemia can cause cardiac arrhythmias. |
| `chloride` | FLOAT | mEq/L | 98-106 | Serum chloride. |
| `bicarbonate` | FLOAT | mEq/L | 22-28 | Serum bicarbonate. Low values indicate metabolic acidosis. |
| `creatinine` | FLOAT | mg/dL | 0.6-1.2 | Serum creatinine. Elevated values indicate renal dysfunction (SOFA renal component). |
| `bun` | FLOAT | mg/dL | 7-20 | Blood urea nitrogen. Elevated with renal dysfunction or dehydration. |
| `albumin` | FLOAT | g/dL | 3.5-5.0 | Serum albumin. Low values indicate malnutrition or capillary leak in sepsis. |

#### Clinical Scores

| Field | Type | Range | Description |
|-------|------|-------|-------------|
| `apache_score` | FLOAT | 0-299 | APACHE III score. Higher = more severe illness. Calculated once per ICU stay (first 24h). Same value repeated across all hours. |
| `gcs_score` | FLOAT | 3-15 | Glasgow Coma Scale. 15 = fully alert, 3 = deep coma. Hourly measurement. SOFA neurological component. |
| `sofa_score` | FLOAT | 0-24 | Sequential Organ Failure Assessment. Calculated per 24h period. Higher = more organ dysfunction. Components: respiration, coagulation, liver, cardiovascular, CNS, renal. |

#### Treatment Flags (Binary)

| Field | Type | Values | Description |
|-------|------|--------|-------------|
| `is_ventilated` | INT | 0 or 1 | Whether the patient is on mechanical ventilation at this hour. 1 = ventilated. Determined by time overlap with ventilation records. |
| `is_on_rrt` | INT | 0 or 1 | Whether the patient is on renal replacement therapy (dialysis) at this hour. 1 = on RRT. Determined by time proximity (within 120 minutes). |

#### Outcome (Static per stay)

| Field | Type | Values | Description |
|-------|------|--------|-------------|
| `hospital_expire_flag` | INT | 0 or 1 | **Primary outcome for RL reward signal.** 0 = survived to hospital discharge, 1 = died in hospital. Same value for all hours of the same stay. |
| `icu_los_days` | FLOAT | days | ICU length of stay in days. Can be used as secondary outcome metric. |

#### Missing Value Handling

- **Vital signs and lab values**: Forward fill → Backward fill → Global mean fill
- **Clinical scores**: Global mean fill
- **Treatment flags**: 0 if no matching record found
- **Demographics**: Static per stay, no missing values expected

---

## Table 2: mimic_sepsis_patient_action (Treatment Actions)

Represents the treatment decisions (vasopressor dosing and fluid administration) applied at each hour. This is the **action** in the RL framework.

### Primary Key
`(subject_id, stay_id, action_hour)`

### Fields

#### Patient Identifiers

| Field | Type | Description |
|-------|------|-------------|
| `subject_id` | INT | Same as in state table. |
| `stay_id` | INT | Same as in state table. |
| `hadm_id` | INT | Same as in state table. |

#### Time Fields

| Field | Type | Description |
|-------|------|-------------|
| `action_hour` | INT | Hour index since ICU admission (0-based). **Aligns with `state_hour`** in the state table. |
| `action_time` | DATETIME | Absolute timestamp (clock-aligned). **Equals `state_time`** for the same hour. |

#### Vasopressor Medications (Hourly total amount)

Each field represents the **total amount (mg) of that drug administered during this hour**, calculated by proportionally distributing `vaso_amount` from medication records across the hours they span.

**Proportional distribution logic**: If a medication record spans multiple hours (e.g., starttime=09:40, endtime=11:20, vaso_amount=100mg, total=100min), the amount is split proportionally:
- 09:00-10:00: 100mg × 20/100 = 20mg
- 10:00-11:00: 100mg × 60/100 = 60mg  
- 11:00-12:00: 100mg × 20/100 = 20mg

Multiple records in the same hour are summed.

| Field | Type | Unit | Source Table | Description |
|-------|------|------|-------------|-------------|
| `norepinephrine` | FLOAT | mg | `Derived.medication_norepinephrine` | Norepinephrine (first-line vasopressor for septic shock). |
| `epinephrine` | FLOAT | mg | `Derived.medication_epinephrine` | Epinephrine (second-line vasopressor). |
| `phenylephrine` | FLOAT | mg | `Derived.medication_phenylephrine` | Phenylephrine (pure alpha-agonist). |
| `dopamine` | FLOAT | mg | `Derived.medication_dopamine` | Dopamine (dose-dependent effects on different receptors). |
| `vasopressin` | FLOAT | units | `Derived.medication_vasopressin` | Vasopressin (non-catecholamine vasopressor). **Note: unit is "units", not mg.** Time fields in source: `vaso_start`/`vaso_end` (not starttime/endtime). |
| `angiotensin` | FLOAT | mg | `Derived.angiotensin` | Angiotensin II (rescue vasopressor). Extracted from `ICU.inputevents` where `itemid=229709`. |

#### Composite Metrics

| Field | Type | Unit | Description |
|-------|------|------|-------------|
| `norepinephrine_equivalent` | FLOAT | mg-equivalent | Norepinephrine Equivalent Dose (NEE). Standardizes all vasopressors to a single comparable metric. **Formula**: `NEE = norepinephrine × 1.0 + epinephrine × 1.0 + phenylephrine / 10.0 + dopamine / 100.0 + vasopressin × 2.5 + angiotensin × 10.0`. Higher NEE = more hemodynamic support needed = sicker patient. |
| `fluid_input` | FLOAT | mL | Total intravenous fluid administered during this hour. Calculated from `ICU.inputevents` by grouping records with the same `linkorderid` (same order with dose/rate modifications), finding the overall time span (min starttime to max endtime), then proportionally distributing `totalamount` across hours. |
| `is_on_vasopressor` | INT | 0 or 1 | Whether any vasopressor was administered this hour. 1 = at least one vasopressor amount > 0. |

#### NEE Conversion Coefficients

| Drug | Coefficient | Meaning |
|------|------------|---------|
| Norepinephrine | × 1.0 | Reference drug |
| Epinephrine | × 1.0 | Equivalent potency to norepinephrine |
| Phenylephrine | × 0.1 (÷10) | 10× less potent |
| Dopamine | × 0.01 (÷100) | 100× less potent |
| Vasopressin | × 2.5 | 2.5× more potent (units to mg-equivalent) |
| Angiotensin II | × 10.0 | 10× more potent |
| Metaraminol | × 0.125 (÷8) | Not available in MIMIC-IV, always 0 |

#### Missing Value Handling

- All medication fields default to **0** when no record exists for that hour (not NULL)
- `is_on_vasopressor` = 0 when all vasopressor amounts are 0

---

## Table 3: valid_medication_sepsis_id (Patient Filter)

A filter table containing only the `stay_id` values of sepsis patients who have **both** vasopressor medication data **and** clinical state data. Use this table to filter the state and action tables for RL training.

### Primary Key
`(stay_id)`

### Fields

| Field | Type | Description |
|-------|------|-------------|
| `stay_id` | INT | ICU stay identifier for patients meeting all criteria: (1) diagnosed with sepsis (in `Derived.sepsis_sepsis3`), (2) have at least one vasopressor record in any of the 5 medication tables, (3) have clinical state data in `mimic_sepsis_patient_state`. |

### Selection Criteria

```
Sepsis patients (Derived.sepsis_sepsis3)
    ∩ Has vasopressor data (any of 5 medication tables)
    ∩ Has state data (mimic_sepsis_patient_state)
    = valid_medication_sepsis_id
```

### Usage

Always filter by this table when building RL datasets:

```sql
-- Get complete state-action trajectories for valid patients
SELECT s.*, a.*
FROM mimic_sepsis_patient_state s
INNER JOIN mimic_sepsis_patient_action a
    ON s.stay_id = a.stay_id AND s.state_hour = a.action_hour
WHERE s.stay_id IN (SELECT stay_id FROM valid_medication_sepsis_id)
ORDER BY s.stay_id, s.state_hour;
```

---

## Reinforcement Learning Mapping

### MDP Definition

| RL Concept | Data Mapping |
|-----------|-------------|
| **Episode** | One ICU stay (`stay_id`). Each episode starts at `hour=0` (ICU admission) and ends at the last hour before ICU discharge. |
| **State s_t** | All fields from `mimic_sepsis_patient_state` at `state_hour = t`. This includes vital signs, lab values, clinical scores, treatment flags, and demographics. |
| **Action a_t** | All medication and fluid fields from `mimic_sepsis_patient_action` at `action_hour = t`. The action space includes 6 vasopressor doses + fluid volume. |
| **Transition** | s_t, a_t → s_{t+1}. The patient's state at hour t+1 is influenced by the treatment given at hour t and the natural disease progression. |
| **Reward r_t** | Not directly stored. Must be designed. Common approaches: (1) Terminal reward: +1 for survival, -1 for death (`hospital_expire_flag`). (2) Intermediate reward: based on changes in SOFA score, lactate, MAP, etc. |
| **Terminal state** | Last hour of the ICU stay. `hospital_expire_flag` indicates the final outcome. |

### Suggested Action Space Discretization

For tabular RL methods, the continuous action space can be discretized:

| Dimension | Discretization | Description |
|-----------|---------------|-------------|
| Vasopressor dose (NEE) | 5 bins: [0, low, medium, high, very high] | Based on `norepinephrine_equivalent` quantiles |
| Fluid volume | 5 bins: [0, low, medium, high, very high] | Based on `fluid_input` quantiles |
| Combined | 25 actions (5 × 5) | Standard approach in sepsis RL literature |

### Suggested State Space Features

| Category | Features | Notes |
|----------|----------|-------|
| Vital signs (7) | heart_rate, systolic_bp, diastolic_bp, mean_bp, respiratory_rate, temperature, spo2 | Most frequently updated |
| Blood gas (6) | ph, pao2, paco2, fio2, pao2_fio2_ratio, lactate | Key for assessing oxygenation and perfusion |
| Blood count (3) | wbc, hemoglobin, platelet | Infection and coagulation markers |
| Chemistry (7) | sodium, potassium, chloride, bicarbonate, creatinine, bun, albumin | Organ function markers |
| Scores (3) | apache_score, gcs_score, sofa_score | Severity assessment |
| Treatment flags (2) | is_ventilated, is_on_rrt | Current interventions |
| Demographics (2) | age, gender | Static features |
| **Total: 30 features** | | |

### Suggested Reward Functions

#### Option 1: Sparse Terminal Reward
```python
if terminal_state:
    reward = +15 if survived else -15
else:
    reward = 0
```

#### Option 2: SOFA-based Intermediate Reward
```python
if terminal_state:
    reward = +15 if survived else -15
else:
    sofa_change = sofa_t - sofa_{t-1}
    reward = -sofa_change  # reward for SOFA decrease
```

#### Option 3: Multi-indicator Reward
```python
if terminal_state:
    reward = +15 if survived else -15
else:
    reward = 0
    # Penalize for worsening indicators
    if lactate_t > lactate_{t-1}: reward -= 1
    if mean_bp_t < 65: reward -= 1
    if sofa_t > sofa_{t-1}: reward -= 1
    # Reward for improving indicators
    if lactate_t < lactate_{t-1}: reward += 0.5
    if mean_bp_t >= 65 and mean_bp_{t-1} < 65: reward += 1
```

---

## Data Statistics

| Metric | Value |
|--------|-------|
| Total sepsis ICU stays | ~33,979 |
| Sepsis patients | ~26,048 |
| Mortality rate | ~15.65% |
| Time resolution | 1 hour |
| Data source | MIMIC-IV v2.2 (2008-2019) |

---

## Important Notes for RL Implementation

1. **Time alignment is critical**: `state_hour` and `action_hour` must match exactly. Both are 0-indexed from the floored ICU admission time.

2. **Use `valid_medication_sepsis_id` as filter**: Not all sepsis patients have vasopressor data. Only patients in this table have meaningful action data.

3. **Action values of 0 mean "no drug given"**: This is a valid action (withholding treatment), not missing data.

4. **State values have been imputed**: Missing vital signs and lab values were filled using forward fill → backward fill → global mean. Be aware this may introduce bias.

5. **`hospital_expire_flag` is the same for all hours**: It represents the final outcome, not the patient's status at each hour. Use it only for terminal reward.

6. **Vasopressin units differ**: Vasopressin is in "units" while all other drugs are in "mg". The NEE formula accounts for this via the ×2.5 coefficient.

7. **Episode length varies**: ICU stays range from a few hours to hundreds of hours. Consider truncating or padding for batch RL methods.

8. **Fluid input includes all IV fluids**: Not just crystalloids. Includes medications delivered via IV, blood products, nutrition, etc. The `totalamount` from `ICU.inputevents` is distributed proportionally across hours based on the order's time span (`linkorderid` grouping).
