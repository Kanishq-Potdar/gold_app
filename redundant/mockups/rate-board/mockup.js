const params = new URLSearchParams(location.search);
const get = (id) => document.getElementById(id);
const all = (selector) => [...document.querySelectorAll(selector)];
const rupees = new Intl.NumberFormat("en-IN", {
  style: "currency", currency: "INR", minimumFractionDigits: 2, maximumFractionDigits: 2,
});
const fineness = { 24: 999, 22: 916, 18: 750, 14: 585 };
const rates = { Gold: 12800, Silver: 187.6, Platinum: 5352.8 };
const pages = ["home", "calculator", "tools"];
const drafts = { cost: "10.5", weight: "100000" };
let mode = "cost";
let metal = "Gold";
let karat = 22;

function goldRate(grade) {
  return rates.Gold * fineness[grade] / 999;
}

function line(label, value, className, qualifier) {
  const row = document.createElement("div");
  const term = document.createElement("dt");
  const description = document.createElement("dd");
  if (className) row.className = className;
  term.textContent = label;
  if (qualifier) {
    const note = document.createElement("small");
    note.textContent = qualifier;
    term.append(note);
  }
  description.textContent = value;
  row.append(term, description);
  return row;
}

get("gold-rates").append(...[24, 22, 18, 14].map((grade) =>
  line(grade + "K", rupees.format(goldRate(grade)), grade === 22 ? "lead" : "")
));
get("other-rates").append(
  line("Silver", rupees.format(rates.Silver), "silver", "999 fine"),
  line("Platinum", rupees.format(rates.Platinum), "platinum"),
);

function setPressed(group, selected) {
  all("[data-" + group + "]").forEach((button) => {
    button.setAttribute("aria-pressed", String(button.dataset[group] === String(selected)));
  });
}

function optionAmount(id) {
  const value = get(id).valueAsNumber;
  return Number.isFinite(value) && value > 0 ? value : 0;
}

function update() {
  const reference = metal === "Gold" ? goldRate(karat) : rates[metal];
  const markup = optionAmount("markup");
  const withMarkup = reference + markup;
  const making = optionAmount("making-amount");
  const percent = get("making-unit").value === "percent";
  const makingPerGram = percent ? withMarkup * making / 100 : making;
  const tax = get("gst").checked ? .03 : 0;
  const perGram = (withMarkup + makingPerGram) * (1 + tax);
  const raw = get("amount").value.trim();
  const amount = /^(\d+\.?\d*|\.\d+)$/.test(raw) ? Number(raw) : NaN;
  const grams = mode === "cost" ? amount : amount / perGram;
  const result = mode === "cost" ? rupees.format(grams * perGram) : grams.toFixed(4) + " g";
  const valid = Number.isFinite(grams) && grams > 0 && Number.isFinite(grams * perGram);
  get("karats").hidden = metal !== "Gold";
  get("unit-rate").textContent = rupees.format(reference) + "/g";
  get("rate-basis").textContent = {
    Gold: karat === 24 ? "Sample IBJA 999 rate" : "Sample rate based on IBJA 999",
    Silver: "Sample IBJA rate for 999 fine",
    Platinum: "Sample spot rate",
  }[metal];
  get("amount-label").textContent = mode === "cost" ? "Net metal weight" : "Budget";
  get("amount-unit").textContent = mode === "cost" ? "grams" : "₹";
  get("estimate-label").textContent = mode === "cost" ? "Estimated cost" : "Estimated weight";
  get("estimate").textContent = valid ? result : "—";
  const exclusions = [tax ? null : "GST", making ? null : "making charges"].filter(Boolean);
  get("estimate-note").textContent = !valid && raw ? "Enter an amount greater than zero."
    : exclusions.length ? "Excludes " + exclusions.join(" and ") : "Includes GST and making charges";
  get("making-summary").textContent = making ? (percent ? making + "%" : rupees.format(making) + "/g") : "Add";
  get("tax-summary").textContent = markup && tax ? rupees.format(markup) + "/g plus GST"
    : markup ? rupees.format(markup) + "/g"
    : tax ? "GST on" : "Edit";
  get("bill-lines").replaceChildren();
  if (valid) {
    const subject = metal === "Gold" ? karat + "K gold" : metal;
    get("bill-lines").append(
      line(subject, grams.toFixed(4) + " g"),
      line("Metal value", rupees.format(grams * reference)),
      line("Markup", rupees.format(grams * markup)),
      line("Making charges", rupees.format(grams * makingPerGram)),
      line("GST", tax ? rupees.format(grams * (withMarkup + makingPerGram) * tax) : "Excluded"),
      line("Estimated total", rupees.format(grams * perGram)),
    );
  }
}

function setKeyboard(open) {
  get("keyboard").hidden = !open;
  document.body.classList.toggle("typing", open);
}

function show(page) {
  setKeyboard(false);
  pages.forEach((name) => { get(name).hidden = page !== name; });
  all("nav [data-page]").forEach((button) => {
    if (button.dataset.page === page) button.setAttribute("aria-current", "page");
    else button.removeAttribute("aria-current");
  });
}

function setCanvas(white) {
  document.body.classList.toggle("white", white);
  get("canvas").textContent = white ? "Try ivory" : "Try white";
}

all("[data-metal]").forEach((button) => button.addEventListener("click", () => {
  metal = button.dataset.metal;
  setPressed("metal", metal);
  update();
}));
all("[data-karat]").forEach((button) => button.addEventListener("click", () => {
  karat = Number(button.dataset.karat);
  setPressed("karat", karat);
  update();
}));
all("[data-mode]").forEach((button) => button.addEventListener("click", () => {
  drafts[mode] = get("amount").value;
  mode = button.dataset.mode;
  get("amount").value = drafts[mode];
  setPressed("mode", mode);
  update();
}));
all("[data-page]").forEach((button) => button.addEventListener("click", () => show(button.dataset.page)));
all("#amount, #making-unit, #making-amount, #markup, #gst").forEach((input) => input.addEventListener("input", update));
get("amount").addEventListener("focus", () => setKeyboard(true));
get("amount").addEventListener("click", () => setKeyboard(true));
get("done").addEventListener("click", () => {
  get("amount").blur();
  setKeyboard(false);
});
all(".keys button").forEach((button) => {
  button.addEventListener("pointerdown", (event) => event.preventDefault());
  button.addEventListener("click", () => {
    const input = get("amount");
    const start = input.selectionStart;
    const end = input.selectionEnd;
    if (button.textContent === "Delete") {
      input.setRangeText("", start === end ? Math.max(0, start - 1) : start, end, "end");
    } else {
      input.setRangeText(button.textContent, start, end, "end");
    }
    update();
  });
});
get("canvas").addEventListener("click", () => setCanvas(!document.body.classList.contains("white")));

if (params.has("capture")) document.body.classList.add("capture");
setCanvas(params.get("canvas") === "white");
const page = pages.includes(params.get("screen")) ? params.get("screen") : "home";
show(page);
update();
if (page === "calculator" && params.has("keyboard")) {
  setKeyboard(true);
  get("amount").focus({ preventScroll: true });
  get("amount").setSelectionRange(get("amount").value.length, get("amount").value.length);
}
