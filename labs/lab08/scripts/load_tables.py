import os
import csv
import tempfile
import psycopg2
from dbfread import DBF

def dbf_to_csv(dbf_path: str, csv_path: str, encoding: str = "cp866") -> list[str]:
    dbf = DBF(dbf_path, encoding=encoding, ignore_missing_memofile=True)
    cols = [c.lower() for c in dbf.field_names]

    with open(csv_path, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        for rec in dbf:
            w.writerow(["" if rec[c] is None else str(rec[c]) for c in dbf.field_names])

    return cols

def copy_csv(cur, schema: str, table: str, cols: list[str], csv_path: str):
    col_list = ", ".join([f'"{c}"' for c in cols])
    sql = f"""
        copy "{schema}"."{table}" ({col_list})
        from stdin with (format csv, delimiter ',', quote '"', escape '"', null '', encoding 'utf8');
    """
    with open(csv_path, "rb") as f:
        cur.copy_expert(sql, f)

def load_dbf_to_table(conn, dbf_path, schema, table, encoding="cp866", truncate=True):
    with conn.cursor() as cur:
        if truncate:
            cur.execute(f'truncate table "{schema}"."{table}";')

        tmp = tempfile.NamedTemporaryFile(mode="w", suffix=".csv", delete=False, encoding="utf-8", newline="")
        tmp_path = tmp.name
        tmp.close()

        try:
            cols = dbf_to_csv(dbf_path, tmp_path, encoding=encoding)
            copy_csv(cur, schema, table, cols, tmp_path)

            cur.execute(f'select count(*) from "{schema}"."{table}";')
            print(f"{schema}.{table}: {cur.fetchone()[0]} rows loaded")
        finally:
            try:
                os.remove(tmp_path)
            except OSError:
                pass

if __name__ == "__main__":
    conn = psycopg2.connect(
        host="localhost", port=15432, dbname="postgres", user="gpadmin", password="gpadmin"
    )
    conn.autocommit = False
    conn.set_client_encoding("utf8")

    date = "2026-01-16"
    try:
        base_dir = "data/kladr_"+ date
        ''' '''
        load_dbf_to_table(conn, os.path.join(base_dir, "KLADR.DBF"),  "stg", "kladr_raw")
        load_dbf_to_table(conn, os.path.join(base_dir, "STREET.DBF"), "stg", "street_raw")
        load_dbf_to_table(conn, os.path.join(base_dir, "DOMA.DBF"),   "stg", "doma_raw")
        
        with conn.cursor() as cur:
            cur.execute("select dm.fn_load_kladr_obj('2026-01-16 00:00:00');")
            print("Витрина создана/обновлена")

        conn.commit()
        
    except:
        conn.rollback()
        raise
    finally:
        conn.close()
