import { XMLParser } from "fast-xml-parser";
import { Element, Text } from "./xml.mjs";
import { Error as GleamError, Ok, toList } from "../gleam.mjs";

const parser = new XMLParser({
  preserveOrder: true,
  ignoreAttributes: false,
  attributeNamePrefix: "",
  removeNSPrefix: true,
  parseTagValue: false,
  parseAttributeValue: false,
  trimValues: false,
  ignoreDeclaration: true,
  ignorePiTags: true,
  commentPropName: false,
  cdataPropName: false,
  htmlEntities: true,
  processEntities: true,
});

function toGleamNode(entry) {
  if (Object.hasOwn(entry, "#text")) {
    return new Text(String(entry["#text"]));
  }

  const tagName = Object.keys(entry).find((key) => key !== ":@");
  if (!tagName) {
    throw new Error("Unexpected XML node without tag name");
  }

  const rawAttrs = entry[":@"] ?? {};
  const attributes = toList(
    Object.entries(rawAttrs).map(([key, value]) => [key, String(value)]),
  );
  const rawChildren = Array.isArray(entry[tagName]) ? entry[tagName] : [];
  const children = toList(rawChildren.map(toGleamNode));

  return new Element(tagName, attributes, children);
}

export function parse(xmlStr) {
  try {
    const parsed = parser.parse(xmlStr, { allowBooleanAttributes: true });
    if (!Array.isArray(parsed)) {
      return new GleamError("Root element expected");
    }
    const rootEntry = parsed.find((entry) => !Object.hasOwn(entry, "#text"));
    if (!rootEntry) {
      return new GleamError("Root element expected");
    }
    return new Ok(toGleamNode(rootEntry));
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    return new GleamError(message);
  }
}
