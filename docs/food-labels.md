# Filling in a food from its nutrition label

When you add or edit a food (**Food › + Add food › + New food**), the
form has a **Fill in from a label** button at the top. It opens a screen
where you paste a nutrition label, as **CSV** or as plain text. As you
paste or type, the screen lists what it found under the box (name,
serving, every nutrient), so you can see whether it worked before
tapping **Fill in**. You can check and change everything again before
saving. The **ⓘ** button on that screen explains the steps below.

Zutsumi never goes online, so it cannot read a photo by itself. The quickest
way is:

1. Take a photo of the label.
2. Tap **Copy the format**. It copies instructions for the CSV format
   below, including the full list of nutrient names.
3. Send the photo and those instructions to an AI assistant of your
   choice. It replies with two lines of CSV.
4. Copy the answer, tap **Paste**, check what was found, tap **Fill in**.

Plain label text also works: copy it from a shop's website or a food
database, or type it.


## The CSV format

CSV is the main format. A food is a flat record, and the columns are
those of the food list, `tables/foods.csv` (see "Module: food" in
`docs/data-format.md`), so what you paste is what goes into the list,
and a row is easy to make or check in a spreadsheet or Python.

```csv
name,measured_in,per,serving_unit,serving_count,serving_amount,energy_kcal,fat_g,saturated_fat_g,carbohydrates_g,sugars_g,fiber_g,proteins_g,sodium_mg,ingredients
Potato chips,g,serving,chips,9,28,150,9,1.5,15,1,1,2,170,"Potatoes, sunflower oil, salt."
```

| Column | Meaning |
| --- | --- |
| `name` | The food's name. Required, with at least one nutrient column, for the text to be read as CSV. |
| `measured_in` | `g` or `ml`. Anything else is taken as `g`. |
| `per` | `serving` if the values are per serving, `100` if per 100 g or 100 ml. Per serving if left empty. The one column `foods.csv` does not have: it lets the numbers be copied as the label prints them, and Zutsumi, not the assistant, works out the values per 100. |
| `serving_unit`, `serving_count`, `serving_amount` | `serving_count` pieces of `serving_unit` weigh `serving_amount` (in `measured_in` units). "2/3 cup (55 g)" is `cup`, `0.667`, `55`. |
| a nutrient, such as `fat_g` | Its value per `per`, in the unit its name ends in. Only the nutrients the label shows need a column. `energy_kj` is turned into kcal if there is no `energy_kcal`; salt is worked out from `sodium_mg` if not given. Any column named as a nutrient (lower-case words joined by `_`, then `_g`, `_mg`, `_ug` or `_kcal`) is kept, even one Zutsumi does not list, such as `inositol_mg`. |
| a % Daily Value, such as `selenium_ug_pct_dv` | For a nutrient the label gives only as a percentage of the Daily Value: the percentage, as a plain number. Zutsumi turns it into the amount with the FDA's Daily Value (for adults and children 4 and older): 25 for selenium is 13.75 µg. If the amount is given too, the amount is used. |
| a nutrient per 100, such as `fat_g_per_100` | Its value per 100, whatever `per` says: the food list's own columns. So rows copied from a `foods.csv` (yours, or the shared list in `foods/`), with its header line, work as they are. |
| `ingredients` | The ingredients, as on the label, in double quotes. |
| `verified` | `1` if the values were checked against a real source (the label, the maker's website, a nutrition database), `0` if any are an estimate. Saved with the food, and shown (and changeable) in its form as "Values verified". |

Details:

- Standard CSV (RFC 4180): a cell with a comma or a quote is in double
  quotes, a quote inside doubled. Words around it (a sentence, a
  ```` ```csv ```` block) are ignored: the first line with a `name`
  column and a nutrient is the header.
- Empty cells are simply not filled in. Nothing is guessed.
- With several rows, the first is read (a meal reads them all, below).
- The food list's bookkeeping columns (`food_id`, `deleted`,
  `created_at`, `updated_at`, `updated_by`) are skipped. Any other
  column that is not a nutrient (a `brand`) is listed under the box as
  "Not used", so nothing is dropped silently. A misspelled nutrient
  (`protien_g`) is kept as a nutrient of its own, and shown with the
  others, so it can be seen and corrected.
- Text that is not CSV in this shape is read as label text (below).


## Pasting a whole meal

To log several foods at once, with new foods added to your list as you
go, use **Food › + Add food › Paste a meal**:

1. Take a photo of each food's nutrition label.
2. Tap **Copy the format** and send it to an AI assistant with the
   photos and how much you ate of each, such as "39 g ham, 76 g cheese,
   46 g crackers, 86 g cherries".
3. Copy the answer and tap **Paste**. The screen lists each food with
   the amount and its energy, marked **New in your foods** or **Already
   in your foods**, and anything it could not read, with the reason.
4. Check the day and time, and tap **Log**.

The CSV has one line per food, written as above, plus how much was
eaten, in one of two columns:

- `amount`: in its `measured_in` units (grams, or ml for drinks), such
  as `46`;
- `unit_count`: in its `serving_unit`, such as `3` tablets or `1`
  bottle. Zutsumi works out the grams from the serving size (from the
  food already in your list, if it is there), and the entry keeps
  both, as when you type "3 tablets" yourself. A food given in pieces
  needs a serving size.

A `time` column (`HH:MM`) is optional; the first time given is the
meal's.

```csv
name,measured_in,per,serving_unit,serving_count,serving_amount,energy_kcal,fat_g,sodium_mg,amount,unit_count,time
Potato chips,g,serving,chips,9,28,150,9,170,46,,12:30
Ham,g,100,,,,110,3,1100,39,,
Ibuprofen,g,serving,tablets,1,0.233,0,,,,3,
```

- A food whose name matches one already in your foods (ignoring
  capitals) is not added again: the entry uses that food and its own
  values, so a pasted label never silently changes a food you have.
- Each new food is saved as a normal food (a row of `foods.csv`), and each
  amount as a normal entry (`food_entry_recorded`): the data looks
  exactly as if you had added them one by one.
- A food without a name, an amount, or energy, or with values (or an
  amount) per serving but no serving size, is not logged; the screen
  says which and why, and the others are still logged.


## Label text

Zutsumi reads the text line by line and ignores anything it does not
recognize. It understands:

- **US-style labels:** "Serving size 9 chips (28g)", "Calories 150",
  "Total Fat 9g", "Saturated Fat 1.5g", "Sodium 170mg", "Total
  Carbohydrate 15g", "Dietary Fiber 1g", "Total Sugars 1g",
  "Protein 2g".
- **European-style labels:** "per 100 g", "Energy 2010 kJ / 480 kcal",
  "Fat 30 g", "of which saturates 3 g", "Carbohydrate 50 g", "of which
  sugars 1 g", "Fibre 4 g", "Protein 6 g", "Salt 1.2 g".
- **Simple `name: value` lines:** `name: Potato chips`,
  `serving: 9 chips = 28 g`, `calories: 150`, `fat: 9 g`, and a line
  `per 100 g` if the values are per 100 g.

Details:

- If the text says "per 100 g" (or "per 100 ml"), the values are taken
  as per 100. Otherwise they are taken as per serving, and the serving
  size is needed to work out the values per 100.
- Energy in kJ only is turned into kcal (1 kcal = 4.184 kJ).
- Sodium is turned into salt (salt = sodium × 2.5) if no salt is given.
- Serving sizes can be fractions: "2/3 cup (55g)".
- Commas work as decimal marks: "3,5 g".
- Every nutrient on the label is kept, including trans fat,
  cholesterol, added sugars, minerals and vitamins. Amounts in mg, mcg
  or µg are turned into each nutrient's own unit. A line with only a %
  daily value ("Vitamin A 10%") is skipped: it gives no amount.
- **Ingredients**: everything after "Ingredients:" up to the next empty
  line is kept as the food's ingredients.


## Entering amounts in pieces

Once a food has a serving size, logging it offers a choice between its
pieces and grams: type **9 chips** and Zutsumi shows "That is 28 g." under
the field, and the calories; type **40 g** and it shows "That is about
12.9 chips". The entry always
stores the grams, plus the number of pieces if you typed pieces (see
`unit_count` in `docs/data-format.md`). Changing an entry saved in grams offers
the food's pieces too, so "0.7 g" of tablets can become "3 tablets".
Whichever way it was typed, the day's list shows a food with a serving
size both ways, such as "18 chips (56 g)": the pieces are worked out
from the serving size when they were not typed. So give foods their
serving size, with the label's own piece (tablet, slice, bottle) as
the unit.
