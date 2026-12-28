import * as fc from 'fast-check';

// What a person types, and what breaks forms: each field kind draws from realistic values first
// and from the edge cases that have broken real forms (length, markup, quoting, unicode, ranges).
const realisticText = fc.constantFrom(
  'Anna Murphy', 'Groceries', 'Rent for January', "Seán O'Brien", 'Monthly budget', 'Holiday fund',
  'anna.murphy@example.com', 'https://example.com/receipt/1042', '12 Main Street, Dublin 2',
);
const edgeText = fc.constantFrom(
  '', ' ', '   leading and trailing   ', 'a'.repeat(5000), '<script>alert(1)</script>',
  '"><img src=x onerror=alert(1)>', "'; DROP TABLE users; --", '../../etc/passwd', '%s%n%x',
  '😀👩‍👩‍👧‍👦', 'ß İ ǅ', 'اختبار', '日本語のテキスト', 'line one\nline two', '\u0000', '‮right-to-left',
);
const realisticNumber = fc.constantFrom('0', '1', '42', '19.99', '250', '1000.50', '12345');
const edgeNumber = fc.constantFrom(
  '-1', '-0', '0.1', '0.30000000000000004', '1e21', '1e-7', '99999999999999999999', '2147483648',
  '-2147483649', 'NaN', 'Infinity', '1,000', '1.2.3', '١٢٣',
);
const realisticDate = fc.constantFrom('2026-01-15', '2026-12-31', '2027-03-08');
const edgeDate = fc.constantFrom(
  '2026-02-29', '0001-01-01', '1900-01-01', '9999-12-31', '2026-13-01', '2026-00-10', '10000-01-01',
);

const mixed = (realistic, edge) => fc.oneof({weight: 3, arbitrary: realistic}, {weight: 2, arbitrary: edge});

export const textValue = mixed(realisticText, edgeText);
export const numberValue = mixed(realisticNumber, edgeNumber);
export const dateValue = mixed(realisticDate, edgeDate);

// The value for a field by its HTML input type; a type that takes free text gets text.
export function valueFor(type) {
  if (type === 'number' || type === 'range') return numberValue;
  if (type === 'date' || type === 'datetime-local' || type === 'month' || type === 'week') return dateValue;
  if (type === 'email') return mixed(fc.constantFrom('anna.murphy@example.com', 'test+tag@example.org'), fc.constantFrom('a@b', '@example.com', 'a b@example.com', 'x'.repeat(300) + '@example.com'));
  return textValue;
}
