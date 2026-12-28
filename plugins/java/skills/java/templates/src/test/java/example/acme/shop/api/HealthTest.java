package example.acme.shop.api;

import example.acme.shop.TestClock;
import org.junit.jupiter.api.Test;

import java.time.Duration;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.stream.IntStream;

import static org.assertj.core.api.Assertions.assertThat;

final class HealthTest {

    private final AtomicInteger _asked = new AtomicInteger();
    private final AtomicBoolean _gone = new AtomicBoolean();
    private final TestClock _clock = new TestClock();
    private final Health _health = new Health(this::ask, _clock);

    @Test
    void aHundredCallsAskTheDatabaseOnce() {
        IntStream.range(0, 100).parallel().forEach(_ -> _health.check());

        assertThat(_asked).hasValue(1);
    }

    @Test
    void aFailureCountsForTenSeconds() {
        _gone.set(true);
        assertThat(_health.check().status()).isEqualTo(503);
        _gone.set(false);

        _clock.givenPassed(Duration.ofMillis(9_999));
        assertThat(_health.check().status()).isEqualTo(503);

        _clock.givenPassed(Duration.ofMillis(1));
        assertThat(_health.check().status()).isEqualTo(200);
    }

    @Test
    void theAnswerKeepsTheReasonToItself() {
        _gone.set(true);

        assertThat(Json.write(_health.check().body())).isEqualTo("""
                {"errors":[{"field":null,"message":"Der Dienst ist gerade gestört."}]}""");
    }

    private void ask() {
        _asked.incrementAndGet();
        if (_gone.get()) {
            throw new IllegalStateException("db.internal does not answer");
        }
    }
}
