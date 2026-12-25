// Asking the book, in the page itself: no other file, no host and no network is needed. It
// searches as tools/knowledge/players.py does, and tests/asked.json holds it to that.
// scripts/book_links.py puts this and the answers into docs/book/src/ask.md.
"use strict";

function askTheBook(made) {
    const little = new Set(made.little.split(" "));
    // What everybody knows who begins the game. Whoever reads here has no save.
    const known = new Set(["journal_seen_ampust", "journal_friend_ampust", "journal_watched_ampust"]);
    const count = new Map();

    function hasCome(moment, isOpen) {
        return isOpen || moment === "" || moment.split("&").every(group => group.split("|").some(part => known.has(part)));
    }

    function stem(word) {
        if (word.length > 4 && word.endsWith("ies")) word = word.slice(0, -3) + "y";
        else if (word.length > 3 && word.endsWith("s") && !word.endsWith("ss")) word = word.slice(0, -1);
        if (word.length > 5 && word.endsWith("ing")) word = word.slice(0, -3);
        else if (word.length > 4 && word.endsWith("ed")) word = word.slice(0, -2);
        if (word.length > 3 && word.endsWith("e")) word = word.slice(0, -1);
        if (word.length > 3 && word.at(-1) === word.at(-2)) word = word.slice(0, -1);
        return word;
    }

    // What a text is about, each word once and as one of all that mean the same.
    function words(text) {
        const found = (text.toLowerCase().replace(/['’]/g, "").match(/[a-z0-9]+/g) || []).map(stem);
        return [...new Set(found.filter(word => !little.has(word)).map(word => Object.hasOwn(made.same, word) ? made.same[word] : word))];
    }

    function kind(text) {
        return (text.toLowerCase().match(/[a-z]+/g) || []).find(word => made.kinds.includes(word)) || "";
    }

    function title(ask) {
        return made.ways[ask.way][0].replace("{name}", ask.name || "");
    }

    const index = made.asks.map(ask => {
        const [, also, isWhole] = made.ways[ask.way];
        const weights = new Map();
        const texts = [title(ask) + " " + also, made.pages[ask.at][1], ask.tell.map(piece => made.pieces[piece][1]).join(" ")];
        texts.forEach((text, place) => words(text).forEach(word => {
            if (!weights.has(word)) weights.set(word, made.worth[place]);
        }));
        for (const word of weights.keys()) count.set(word, (count.get(word) || 0) + 1);
        return { weights, title: words(title(ask)), kind: kind(title(ask)), name: isWhole ? words(ask.name) : [] };
    });

    // A word that many questions have says little, and one that none has says most.
    const rare = word => Math.log(1 + index.length / (count.get(word) || 1));
    const sum = list => list.map(rare).reduce((all, one) => all + one, 0);

    // [number, how sure], the best first.
    function search(text) {
        const asked = words(text), askedKind = kind(text), whole = sum(asked);
        const found = [];
        index.forEach((entry, number) => {
            if (!entry.name.every(word => asked.includes(word))) return;
            const sure = asked.reduce((all, word) => all + rare(word) * (entry.weights.get(word) || 0), 0) / whole;
            if (!(sure > 0)) return;
            const close = sum(entry.title.filter(word => asked.includes(word))) / Math.max(1, sum(entry.title));
            const order = sure + made.close * close + (askedKind && askedKind === entry.kind ? made.same_kind : 0);
            found.push([number, sure, Math.round(order * 1e6) + (sure >= made.sure ? 1e8 : 0)]);
        });
        return found.sort((left, right) => right[2] - left[2] || left[0] - right[0]);
    }

    function told(number, isOpen) {
        const ask = made.asks[number], paragraphs = [];
        if (!hasCome(made.moments[ask.when || 0], isOpen)) return paragraphs;
        for (const piece of ask.tell) {
            const [moment, text, goesOn] = made.pieces[piece];
            if (hasCome(made.moments[moment], isOpen)) paragraphs.push([text, Boolean(goesOn) && paragraphs.length > 0]);
        }
        return paragraphs;
    }

    // `isOpen` when the reader wants to know everything.
    function of(number, isOpen) {
        const ask = made.asks[number], paragraphs = told(number, isOpen);
        if (!paragraphs.length) return { known: "later", number, question: "", says: made.say.secret, hint: "", more: [], page: "", address: "" };
        const more = [];
        for (const [text, goesOn] of paragraphs.slice(1)) {
            if (goesOn && more.length) more[more.length - 1] += " " + text;
            else more.push(text);
        }
        const [address, page, moment] = made.pages[ask.at];
        const isNamed = hasCome(made.moments[moment], isOpen);
        return { known: "yes", number, question: title(ask), says: "", hint: paragraphs[0][0], more, page: isNamed ? page : "", address: isNamed ? address : "" };
    }

    function answer(text, isOpen) {
        const found = search(text);
        // Of those that fit as well as the first, rather one that may be told.
        const first = found.find(entry => entry[1] >= found[0][1] && told(entry[0], isOpen).length) || found[0];
        const result = found.length && found[0][1] >= made.sure ? of(first[0], isOpen)
            : { known: "no", question: "", says: made.say.unknown, hint: "", more: [], page: "", address: "" };
        result.others = found.map(entry => entry[0]).filter(number => told(number, false).length && title(made.asks[number]) !== result.question).slice(0, 3);
        return result;
    }

    // What somebody may want to know who has only begun.
    function first() {
        return made.asks.map((ask, number) => number).filter(number => made.ways[made.asks[number].way][3].includes("new") && told(number, false).length);
    }

    return { answer, of, first, question: number => title(made.asks[number]) };
}

function showAskTheBook(room) {
    const book = askTheBook(JSON.parse(document.getElementById("ask-answers").textContent));
    const [form, shown, list] = ["form", "[data-answer]", "[data-questions]"].map(part => room.querySelector(part));
    const field = form.querySelector("input");

    function add(parent, tag, text) {
        const part = document.createElement(tag);
        part.textContent = text;
        parent.append(part);
        return part;
    }

    function offer(parent, text, action) {
        const button = add(parent, "button", text);
        button.type = "button";
        button.addEventListener("click", action);
        return button;
    }

    function show(answer) {
        shown.replaceChildren();
        add(shown, "h2", answer.question || answer.says);
        if (answer.hint) add(shown, "p", answer.hint);
        if (answer.known === "later") {
            offer(shown, "Tell me anyway", () => show({ ...book.of(answer.number, true), others: [] }));
        }
        if (answer.more.length) {
            const more = offer(shown, "Tell me more", () => more.replaceWith(...answer.more.map(text => add(shown, "p", text))));
        }
        if (answer.address) {
            const link = add(add(shown, "p", "In the book: "), "a", answer.page);
            link.href = answer.address.replace(/(^|\/)README\.md/, "$1index.md").replace(".md", ".html");
        }
        if (answer.others.length) questions(answer.others);
    }

    function questions(numbers) {
        list.replaceChildren();
        for (const number of numbers) {
            offer(add(list, "li", ""), book.question(number), () => show({ ...book.of(number, false), others: [] }));
        }
    }

    form.addEventListener("submit", event => {
        event.preventDefault();
        if (field.value.trim()) show(book.answer(field.value, false));
    });
    // The arrows and some letters turn the pages of the book.
    room.addEventListener("keydown", event => event.stopPropagation());
    questions(book.first());
    room.hidden = false;
}

if (typeof module !== "undefined") module.exports = askTheBook;
else showAskTheBook(document.getElementById("question-field"));
