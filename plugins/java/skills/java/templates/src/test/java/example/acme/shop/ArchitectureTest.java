package example.acme.shop;

import com.tngtech.archunit.base.DescribedPredicate;
import com.tngtech.archunit.core.domain.JavaClasses;
import com.tngtech.archunit.core.domain.JavaModifier;
import com.tngtech.archunit.core.importer.ClassFileImporter;
import com.tngtech.archunit.core.importer.ImportOption;
import example.acme.shop.database.Database;
import example.acme.shop.database.Transactions;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.Map;
import java.util.UUID;

import static com.tngtech.archunit.core.domain.JavaClass.Predicates.belongToAnyOf;
import static com.tngtech.archunit.core.domain.JavaClass.Predicates.resideInAPackage;
import static com.tngtech.archunit.core.domain.JavaClass.Predicates.simpleNameEndingWith;
import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.classes;
import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.methods;
import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.noClasses;
import static com.tngtech.archunit.library.dependencies.SlicesRuleDefinition.slices;
import static org.assertj.core.api.Assertions.assertThat;

/** Plain tests, so that Surefire counts them; a rule that finds no class to check fails by itself. */
final class ArchitectureTest {

    private static final String ROOT = "example.acme.shop";
    private static final String GENERATED = ROOT + ".generated..";
    // A switch over an enum compiles into a class of its own, such as OrderRepository$1.
    private static final String REPOSITORIES = ".*Repository(\\$.*)?";
    // Each area and the one schema that only its own repositories read.
    private static final Map<String, String> SCHEMAS = Map.of(
            "order",
            "sales",
            "product",
            "catalog",
            "stock",
            "stock"
    );
    private static final JavaClasses MAIN = new ClassFileImporter()
            .withImportOption(ImportOption.Predefined.DO_NOT_INCLUDE_TESTS)
            .importPackages(ROOT)
            .that(DescribedPredicate.not(resideInAPackage(GENERATED)));
    private static final JavaClasses TESTS = new ClassFileImporter()
            .withImportOption(ImportOption.Predefined.ONLY_INCLUDE_TESTS)
            .importPackages(ROOT);

    @Test
    void findsTheOperations() {
        assertThat(MAIN.that(simpleNameEndingWith("Usecase"))).hasSizeGreaterThanOrEqualTo(3);
        assertThat(TESTS).isNotEmpty();
    }

    @Test
    void anEntranceOnlyCallsAccesses() {
        noClasses().that().resideInAPackage("..api..")
                .should().dependOnClassesThat(simpleNameEndingWith("Usecase")
                        .or(simpleNameEndingWith("Lookup"))
                        .or(simpleNameEndingWith("Repository"))
                        .or(belongToAnyOf(Database.class, Transactions.class)))
                .check(MAIN);
    }

    @Test
    void onlyRepositoriesReachTheDatabase() {
        noClasses().that().haveNameNotMatching(REPOSITORIES)
                .and().resideOutsideOfPackage("..database..")
                .should().dependOnClassesThat().resideInAnyPackage(
                        "org.jooq..",
                        "java.sql..",
                        GENERATED
                )
                .check(MAIN);
        noClasses().that().haveNameMatching(".*(Access|Usecase|Lookup)")
                .should().dependOnClassesThat().belongToAnyOf(Database.class)
                .check(MAIN);
    }

    @Test
    void anAreaReadsOnlyItsOwnTables() {
        SCHEMAS.forEach((area, schema) -> noClasses().that().resideOutsideOfPackage(ROOT + "." + area + "..")
                .should().dependOnClassesThat().resideInAPackage(ROOT + ".generated." + schema + "..")
                .check(MAIN));
    }

    @Test
    void aRowEndsInItsRepository() {
        methods().that().areDeclaredInClassesThat().haveSimpleNameEndingWith("Repository")
                .and().areNotPrivate()
                .should().notHaveRawReturnType(resideInAPackage("org.jooq..").or(resideInAPackage(GENERATED)))
                .check(MAIN);
    }

    @Test
    void onlyTheEntranceKnowsHttp() {
        noClasses().that().resideOutsideOfPackage("..api..")
                .should().dependOnClassesThat().resideInAnyPackage("io.javalin..", "jakarta.servlet..")
                .check(MAIN);
    }

    @Test
    void rulesArePure() {
        noClasses().that().haveSimpleNameEndingWith("Rules")
                .should().dependOnClassesThat(simpleNameEndingWith("Repository")
                        .or(simpleNameEndingWith("Usecase"))
                        .or(resideInAPackage("..database.."))
                        .or(resideInAPackage("..api..")))
                .check(MAIN);
    }

    @Test
    void onlyOperationsOpenATransaction() {
        noClasses().that().haveSimpleNameNotEndingWith("Usecase")
                .and().doNotBelongToAnyOf(Transactions.class)
                .should().callMethodWhere(DescribedPredicate.describe(
                        "opens a transaction",
                        call -> call.getTargetOwner().isEquivalentTo(Transactions.class) && "run".equals(call.getName())
                ))
                .check(MAIN);
    }

    @Test
    void areasDoNotDependOnEachOtherInCircles() {
        slices().matching(ROOT + ".(*)..").should().beFreeOfCycles().check(MAIN);
    }

    @Test
    void classesAreFinal() {
        classes().that().areNotInterfaces()
                .and().areNotAnonymousClasses()
                .and().doNotHaveModifier(JavaModifier.ABSTRACT)
                .should().haveModifier(JavaModifier.FINAL)
                .check(MAIN);
    }

    @Test
    void timeAndKeysComeFromOutside() {
        noClasses().should().callMethod(Instant.class, "now")
                .orShould().callMethod(UUID.class, "randomUUID")
                .check(MAIN);
    }

    @Test
    void namesSayWhatForAndNothingPrints() {
        noClasses().should().haveNameMatching(".*(Utils?|Manager|Helper)")
                .orShould().accessField(System.class, "out")
                .orShould().accessField(System.class, "err")
                .check(MAIN);
    }

    @Test
    void testsNeitherSleepNorMock() {
        noClasses().should().callMethod(
                        Thread.class,
                        "sleep",
                        long.class
                )
                .orShould().dependOnClassesThat().resideInAnyPackage(
                        "org.mockito..",
                        "org.easymock..",
                        "io.mockk.."
                )
                .check(TESTS);
    }
}
