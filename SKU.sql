ALTER PROCEDURE usp_item_accuracy_report 
    @ReportType NVARCHAR(20), 
    @StartDate DATETIME, 
    @EndDate DATETIME, 
    @ClientCode NVARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        DECLARE @StartDateActual DATETIME = ISNULL(@StartDate, '1900-01-01');
        DECLARE @EndDateActual DATETIME = ISNULL(@EndDate, GETDATE());

        IF @ReportType = 'SKU'
        BEGIN
            SELECT
                sto.wh_id, 
                ISNULL(cca.client_code, '') AS client_code, 
                sto.item_number, 
                COUNT(DISTINCT sto.location_id) AS total_locations_with_sku, 
                ISNULL(COUNT(DISTINCT cca.source_location_id), 0) AS total_adjustments_for_sku, 
                COUNT(DISTINCT sto.location_id) - ISNULL(COUNT(DISTINCT cca.source_location_id), 0) AS Discrepancy, 
                CAST(
                    CASE 
                        WHEN COUNT(DISTINCT sto.location_id) = 0 THEN '0%'
                        ELSE CAST(ROUND(CAST(ISNULL(COUNT(DISTINCT cca.source_location_id), 0) AS FLOAT) 
                            / COUNT(DISTINCT sto.location_id) * 100, 2) AS VARCHAR) + '%'
                    END AS VARCHAR
                ) AS [SKU Accuracy %],
                NULL AS ErrorMessage
            FROM t_stored_item sto WITH (NOLOCK) 
            INNER JOIN t_location loc WITH (NOLOCK) 
                ON sto.location_id = loc.location_id 
                AND sto.wh_id = loc.wh_id 
                AND loc.type IN ('M', 'I')
            INNER JOIN t_cc_ccc_adjustment cca WITH (NOLOCK) 
                ON sto.wh_id = cca.wh_id 
                AND sto.item_number = cca.item_number 
                AND cca.adjust_datetime BETWEEN @StartDateActual AND @EndDateActual
            WHERE sto.type = 0
                AND (ISNULL(@ClientCode, '') = '' OR ISNULL(cca.client_code, '') = @ClientCode)
            GROUP BY sto.wh_id, sto.item_number, cca.client_code
            ORDER BY cca.client_code, sto.wh_id, sto.item_number;
        END
        ELSE
        BEGIN
            -- Return empty result set if ReportType is not 'SKU'
            SELECT 
                NULL AS wh_id,
                NULL AS client_code,
                NULL AS item_number,
                0 AS total_locations_with_sku,
                0 AS total_adjustments_for_sku,
                0 AS Discrepancy,
                '0%' AS [SKU Accuracy %],
                NULL AS ErrorMessage
            WHERE 1 = 0;
        END
    END TRY
    BEGIN CATCH
        -- Return a result set with error message to SSRS
        SELECT 
            NULL AS wh_id,
            NULL AS client_code,
            NULL AS item_number,
            0 AS total_locations_with_sku,
            0 AS total_adjustments_for_sku,
            0 AS Discrepancy,
            '0%' AS [SKU Accuracy %],
            'Error ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + ': ' + ERROR_MESSAGE() AS ErrorMessage;
    END CATCH
END
  EXEC usp_item_accuracy_report'SKU','07-01-2025','07-28-2025','CBR'