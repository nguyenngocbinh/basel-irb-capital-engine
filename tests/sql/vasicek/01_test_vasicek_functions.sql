SET NOCOUNT ON;

IF OBJECT_ID(N'basel_irb.fn_NormalInverse', N'FN') IS NULL
    THROW 51900, 'basel_irb.fn_NormalInverse must be deployed before running this test.', 1;

IF OBJECT_ID(N'basel_irb.fn_NormalCdf', N'FN') IS NULL
    THROW 51901, 'basel_irb.fn_NormalCdf must be deployed before running this test.', 1;

DECLARE
    @Tolerance float = 0.000001,
    @Actual float,
    @Expected float,
    @Z float,
    @ConditionalPD float;

IF basel_irb.fn_NormalInverse(0.0) IS NOT NULL
    THROW 51902, 'Normal inverse must return NULL for probability 0.', 1;

IF basel_irb.fn_NormalInverse(1.0) IS NOT NULL
    THROW 51903, 'Normal inverse must return NULL for probability 1.', 1;

IF basel_irb.fn_NormalCdf(NULL) IS NOT NULL
    THROW 51904, 'Normal CDF must return NULL for NULL input.', 1;

SET @Actual = basel_irb.fn_NormalInverse(0.5);
IF ABS(@Actual) > @Tolerance
    THROW 51905, 'Normal inverse failed at probability 0.5.', 1;

SET @Actual = basel_irb.fn_NormalInverse(0.999);
SET @Expected = 3.090232306167813;
IF ABS(@Actual - @Expected) > @Tolerance
    THROW 51906, 'Normal inverse failed at probability 0.999.', 1;

SET @Actual = basel_irb.fn_NormalCdf(0.0);
SET @Expected = 0.5;
IF ABS(@Actual - @Expected) > @Tolerance
    THROW 51907, 'Normal CDF failed at value 0.', 1;

SET @Actual = basel_irb.fn_NormalCdf(1.959963984540054);
SET @Expected = 0.975;
IF ABS(@Actual - @Expected) > @Tolerance
    THROW 51908, 'Normal CDF failed at the 97.5th percentile.', 1;

SET @Actual = basel_irb.fn_NormalCdf(-1.959963984540054);
SET @Expected = 0.025;
IF ABS(@Actual - @Expected) > @Tolerance
    THROW 51909, 'Normal CDF failed at the 2.5th percentile.', 1;

SET @Z = basel_irb.fn_NormalInverse(0.01);
SET @ConditionalPD = basel_irb.fn_NormalCdf
(
    (@Z + SQRT(0.15) * basel_irb.fn_NormalInverse(0.999))
    / SQRT(1.0 - 0.15)
);
SET @Expected = 0.110264756554746;
IF ABS(@ConditionalPD - @Expected) > 0.00001
    THROW 51910, 'Vasicek conditional PD benchmark failed for PD 1%, R 15%, confidence 99.9%.', 1;

SET @Z = basel_irb.fn_NormalInverse(0.02);
SET @ConditionalPD = basel_irb.fn_NormalCdf
(
    (@Z + SQRT(0.04) * basel_irb.fn_NormalInverse(0.999))
    / SQRT(1.0 - 0.04)
);
SET @Expected = 0.0714184965458514;
IF ABS(@ConditionalPD - @Expected) > 0.00001
    THROW 51911, 'Vasicek conditional PD benchmark failed for PD 2%, R 4%, confidence 99.9%.', 1;

PRINT 'All Vasicek SQL tests passed.';
GO
