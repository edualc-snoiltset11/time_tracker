"""A simple command-line calculator app."""


def add(a, b):
    return a + b


def subtract(a, b):
    return a - b


def multiply(a, b):
    return a * b


def divide(a, b):
    if b == 0:
        raise ValueError("Cannot divide by zero")
    return a / b


OPERATIONS = {
    "+": add,
    "-": subtract,
    "*": multiply,
    "/": divide,
}


def calculate(a, op, b):
    if op not in OPERATIONS:
        raise ValueError(f"Unknown operator: {op}")
    return OPERATIONS[op](a, b)


def main():
    print("Simple Calculator")
    print("Enter an expression like: 3 + 4")
    print("Operators: + - * /   (type 'q' to quit)")

    while True:
        expr = input("> ").strip()
        if expr.lower() in ("q", "quit", "exit"):
            break

        parts = expr.split()
        if len(parts) != 3:
            print("Please enter in the form: <number> <operator> <number>")
            continue

        try:
            a = float(parts[0])
            b = float(parts[2])
            result = calculate(a, parts[1], b)
            # Show integers without trailing .0
            if result == int(result):
                result = int(result)
            print(f"= {result}")
        except ValueError as e:
            print(f"Error: {e}")


if __name__ == "__main__":
    main()
