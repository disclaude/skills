package example.acme.shop.api;

import com.fasterxml.jackson.annotation.JsonAutoDetect.Visibility;
import com.fasterxml.jackson.annotation.PropertyAccessor;
import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.DeserializationFeature;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.SerializationFeature;
import com.fasterxml.jackson.databind.json.JsonMapper;
import com.fasterxml.jackson.datatype.eclipsecollections.EclipseCollectionsModule;
import com.fasterxml.jackson.datatype.jdk8.Jdk8Module;
import com.fasterxml.jackson.datatype.jsr310.JavaTimeModule;
import io.javalin.http.Context;
import io.javalin.json.JavalinJackson;

import java.nio.charset.IllegalCharsetNameException;
import java.nio.charset.UnsupportedCharsetException;
import java.util.Optional;

final class Json {

    /** The only mapper: a second one would miss the modules. */
    private static final ObjectMapper MAPPER = JsonMapper.builder()
            .addModules(
                    new Jdk8Module(),
                    new JavaTimeModule(),
                    new EclipseCollectionsModule()
            )
            .disable(SerializationFeature.WRITE_DATES_AS_TIMESTAMPS)
            // Otherwise a second value goes unnoticed, and 1.9 becomes 1.
            .enable(DeserializationFeature.FAIL_ON_TRAILING_TOKENS)
            .disable(DeserializationFeature.ACCEPT_FLOAT_AS_INT)
            .visibility(PropertyAccessor.ALL, Visibility.NONE)
            .visibility(PropertyAccessor.FIELD, Visibility.ANY)
            .visibility(PropertyAccessor.CREATOR, Visibility.ANY)
            .build();

    private Json() {
    }

    static JavalinJackson forJavalin() {
        return new JavalinJackson(MAPPER, false);
    }

    static String write(final Object value) {
        try {
            return MAPPER.writeValueAsString(value);
        } catch (final JsonProcessingException failure) {
            throw new IllegalStateException("cannot write " + value.getClass(), failure);
        }
    }

    /** Instead of context.bodyAsClass, which turns the body "null" into a 500. */
    static <T> T read(final Context context, final Class<T> type) {
        try {
            return Optional.ofNullable(MAPPER.readValue(context.body(), type)).orElseThrow(InvalidInput::unreadable);
        } catch (final JsonProcessingException | IllegalCharsetNameException | UnsupportedCharsetException _) {
            // The header names the charset, so the client can break it as well as the body.
            throw InvalidInput.unreadable();
        }
    }
}
