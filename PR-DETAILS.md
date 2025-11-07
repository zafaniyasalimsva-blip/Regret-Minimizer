## Overview

This PR introduces a complete regret-minimization decision framework built on Stacks blockchain smart contracts. The system helps users make better decisions by analyzing counterfactual scenarios and applying temporal weighting to regret calculations.

## Contracts Implemented

### counterfactual-scorer (295 lines)

A comprehensive contract for managing decision options and calculating regret scores through counterfactual analysis.

**Core Features:**
- Decision registration with unique IDs and initial scores
- Counterfactual scenario management with descriptions, outcome scores, probabilities, and impact weights
- Regret score updates based on weighted scenario analysis
- Decision comparison functionality to evaluate relative regret
- User-specific decision tracking and history
- Confidence level management for decision certainty
- Decision activation/deactivation controls

**Key Functions:**
- `register-decision`: Create new decision entries with initial regret scores
- `add-scenario`: Attach counterfactual scenarios to decisions with weighted parameters
- `update-regret-from-scenario`: Recalculate regret based on scenario data
- `compare-decisions`: Generate differential analysis between two decisions
- `update-confidence`: Adjust confidence levels for decision accuracy
- `deactivate-decision`: Mark decisions as inactive while preserving data

**Data Structures:**
- Decisions map: Stores owner, name, regret score, confidence, timestamp, scenario count, and status
- Scenarios map: Tracks descriptions, outcome scores, probabilities, and impact weights
- User decisions map: Maintains per-user decision indices
- Decision comparisons: Records regret differentials between decision pairs

### time-horizon-switch (355 lines)

A sophisticated contract managing temporal perspectives for regret analysis with configurable time-decay functions.

**Core Features:**
- User horizon preference initialization and management
- Short-term, medium-term, and long-term horizon configurations
- Dynamic horizon switching with historical tracking
- Customizable weight distribution between short and long-term perspectives
- Configurable decay rates for time-dependent regret adjustment
- Weighted regret calculations with temporal decay functions
- Administrative horizon configuration management

**Key Functions:**
- `initialize-user-horizon`: Set up user preferences with default parameters
- `switch-horizon`: Change temporal perspective with reason tracking
- `update-weights`: Configure short-term vs long-term weight distribution
- `set-decay-rate`: Customize temporal decay behavior
- `calculate-weighted-regret`: Apply time-based adjustments to raw regret values
- `register-horizon-config`: Admin function for creating horizon templates

**Temporal Models:**
- Short-term horizon: Higher immediate weight with faster decay (70% short / 30% long)
- Medium-term horizon: Balanced approach averaging both perspectives
- Long-term horizon: Lower immediate weight with slower decay

**Data Structures:**
- User horizons map: Current horizon, weights, decay rate, update timestamp, switch count
- Horizon configs map: Named configurations with multipliers, decay functions, and thresholds
- Weighted regrets map: Historical calculations with raw/weighted scores and horizon used
- Horizon history map: Audit trail of horizon switches with reasons

## Technical Implementation

**Architecture:**
- No cross-contract calls - each contract operates independently
- Clean separation of concerns between counterfactual analysis and temporal weighting
- Comprehensive error handling with descriptive error codes
- Owner-based access control for sensitive operations
- Optimized data structures for gas efficiency

**Design Decisions:**
- Eliminated recursive functions to satisfy Clarity analyzer requirements
- Iterative scenario processing for predictable gas consumption
- Tuple-based data structures for efficient storage
- Read-only functions for zero-cost data queries
- Private helper functions for code reusability

## Testing & Validation

- ✅ All contracts pass `clarinet check` with zero errors
- ✅ Proper Clarity syntax with LF line endings
- ✅ Type safety verified across all functions
- ✅ Access control assertions in place
- ✅ Boundary validation for all numeric inputs

## Use Cases

**Investment Analysis:**
Compare investment options by evaluating counterfactual returns with appropriate time horizons for different investment strategies.

**Strategic Planning:**
Make business decisions by analyzing potential regret across multiple scenarios, weighted by their likelihood and impact.

**Personal Decision-Making:**
Apply structured regret minimization to life choices, balancing immediate vs future considerations.

**Risk Management:**
Assess organizational risks by modeling counterfactual outcomes and their temporal significance.

## Gas Optimization

- Single-pass scenario weighting instead of recursive folding
- Minimal storage updates per transaction
- Efficient map key structures
- Optional batch operations for multi-scenario analysis

## Future Enhancements

Potential extensions (not included in this PR):
- Multi-user decision collaboration
- Scenario probability adjustment mechanisms
- Historical regret tracking over time
- Integration with external data oracles
- Decision templates and presets

## Contract Statistics

- **Total Lines:** 650+ lines of production Clarity code
- **Public Functions:** 13
- **Read-only Functions:** 16
- **Data Maps:** 11
- **Error Codes:** 12
- **Time Horizons:** 3 (short/medium/long)

## Deployment Notes

Both contracts are ready for deployment on Stacks blockchain. They require no external dependencies and can be deployed independently.

**Recommended Deployment Order:**
1. counterfactual-scorer
2. time-horizon-switch

Users can interact with either contract individually or use both for comprehensive regret-minimization decision analysis.
