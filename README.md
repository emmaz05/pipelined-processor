# Pipelined Processor

A software/hardware simulation of a **5-stage pipelined processor** (Fetch, Decode, Execute, Memory, Writeback) with **LRU caching** and **parallelized execution**. This project demonstrates CPU architecture concepts, cache optimization, and parallel programming in a modular and testable design.

## Project Description

This project simulates a classic pipelined processor capable of executing assembly-like instructions while handling hazards, maintaining data consistency between stages, and optimizing memory access through a Least Recently Used (LRU) cache. The processor is **parallelized**, allowing multiple pipeline stages to execute simultaneously for improved performance.  

Key aspects of the project include:
- Modular implementation of **Fetch, Decode, Execute, Memory, and Writeback stages**.
- Implementation of an **LRU cache** for efficient memory access.
- Support for **assembly instruction parsing and execution**.
- **Unit tests** and verification scripts to ensure correctness.
- Emphasis on **software engineering practices**, including modularity, abstractions, and maintainable code.

This project was completed as part of an advanced computer systems class, highlighting skills in **CPU architecture, memory hierarchy, parallelization, and software construction**.

## Features
- 5-stage pipelined processor simulation.
- LRU cache for memory optimization.
- Parallelized stage execution.
- Modular code for each pipeline stage.
- Automated testing scripts for correctness verification.
- Assembly instruction parsing and execution.

## Technologies Used
- **Languages:** C, Assembly-like scripts, Python (for testing), MAXScript
- **Build tools:** Makefile for compilation and running tests
- **Testing:** Python scripts (`test.py`, `test_all.py`) and microtests

## How to Run

```bash
# 1. Clone the repository
git clone https://github.com/emmaz05/pipelined-processor.git

# 2. Navigate into the repo
cd pipelined-processor

# 3. Build the processor
make

# 4. Run tests
./run_tests.sh   # or
python3 test_all.py
```

## Project Highlights

- Implemented pipeline stage communication with data forwarding and hazard handling
- Optimized cache behavior with LRU replacement policy
- Demonstrated parallelized execution across pipeline stages
- Modular design allows easy modification or extension of individual stages
- Designed robust testing strategy using automated and manual tests

## Learning Outcomes

- Practical understanding of processor architecture and pipelining
- Experience with parallel programming and thread-safe design
- Knowledge of cache optimization and memory management
- Strengthened software construction and testing practices
