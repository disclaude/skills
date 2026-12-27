package example.acme.shop;

/** A record prints its fields, so a secret needs a type that does not. */
public record Secret(String value) {

    @Override
    public String toString() {
        return "***";
    }
}
