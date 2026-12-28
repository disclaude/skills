package example.acme.shop;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;

/** Stands still until a test moves it. */
public final class TestClock extends Clock {

    private Instant _now = Instant.parse("2027-05-03T04:12:00Z");

    public TestClock givenPassed(final Duration time) {
        _now = _now.plus(time);
        return this;
    }

    @Override
    public Instant instant() {
        return _now;
    }

    @Override
    public ZoneId getZone() {
        return ZoneOffset.UTC;
    }

    @Override
    public Clock withZone(final ZoneId zone) {
        throw new UnsupportedOperationException();
    }
}
