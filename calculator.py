#!/usr/bin/env python3
"""A simple command-line calculator."""


def add(a, b):
    return a + b


def subtract(a, b):
    return a - b


def multiply(a, b):
    return a * b


def divide(a, b):
    if b == 0:
        raise ZeroDivisionError("Cannot divide by zero")
    return a / b


OPERATIONS = {
    "+": add,
    "-": subtract,
    "*": multiply,
    "/": divide,
}


def calculate(a, op, b):
    """Apply operator `op` to operands `a` and `b`."""
    if op not in OPERATIONS:
        raise ValueError(f"Unknown operator: {op!r}. Use one of {', '.join(OPERATIONS)}.")
    return OPERATIONS[op](a, b)


def main():
    print("Simple Calculator (enter 'q' to quit)")
    while True:
        expr = input("> ").strip()
        if expr.lower() in ("q", "quit", "exit"):
            break

        parts = expr.split()
        if len(parts) != 3:
            print("Please enter an expression like: 3 + 4")
            continue

        num1, op, num2 = parts
        try:
            result = calculate(float(num1), op, float(num2))
        except ValueError as e:
            print(f"Error: {e}")
        except ZeroDivisionError as e:
            print(f"Error: {e}")
        else:
            # Show whole numbers without a trailing .0
            if result == int(result):
                result = int(result)
            print(f"= {result}")


if __name__ == "__main__":
    main()
