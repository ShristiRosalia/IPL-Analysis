use ipl ;

-- 1.	List the different dtypes of columns in table “ball_by_ball” (using information schema) (Objective Question)

select * from ball_by_ball ;

select sum(Extra_Runs) from Extra_Runs ;
select count(Extra_runs) from Extra_Runs ;
select match_id from matches ;
select team_id from team ;


-- 2.	What is the total number of runs scored in 1st season by RCB (Objective Question) 

SELECT 
    Runs.RCB_Normal_Runs,
		Extras.RCB_Extra_Runs,
    Runs.RCB_Normal_Runs + Extras.RCB_Extra_Runs AS Total_Runs
FROM
(
    SELECT 
        SUM(BbB.Runs_Scored) AS RCB_Normal_Runs
    FROM Ball_by_Ball BbB
    JOIN Matches M ON BbB.Match_Id = M.Match_Id
    WHERE M.Season_Id = 1
      AND BbB.Team_Batting = (
          SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore'
      )
) AS Runs,
(
    SELECT 
        SUM(ER.Extra_Runs) AS RCB_Extra_Runs
    FROM Extra_Runs ER
    JOIN Matches M ON ER.Match_Id = M.Match_Id
    WHERE M.Season_Id = 1
      AND ER.Match_Id IN (
          SELECT Match_Id FROM Ball_by_Ball BbB
          WHERE BbB.Team_Batting = (
              SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore'
          )
      )
) AS Extras;

-- to see the datatypes and data values in team table
select * from Team;

-- To confirm that RCB has no matches in season 1
SELECT DISTINCT M.Season_Id, T.Team_Name
FROM Matches M
JOIN Ball_by_Ball B ON M.Match_Id = B.Match_Id
JOIN Team T ON B.Team_Batting = T.Team_Id
WHERE T.Team_Name = 'Royal Challengers Bangalore';


-- 3.	How many players were more than the age of 25 during season 2014?  (Objective Question)


SELECT COUNT(DISTINCT P.Player_Id) AS Players_Above_25
FROM Player P
JOIN Player_Match PM ON P.Player_Id = PM.Player_Id
JOIN Matches M ON PM.Match_Id = M.Match_Id
JOIN Season S ON M.Season_Id = S.Season_Id
WHERE S.Season_Year = 2014
  AND TIMESTAMPDIFF(YEAR, P.DOB, M.Match_Date) > 25;
  
-- 4.	How many matches did RCB win in 2013? (Objective Question)  
  
  SELECT COUNT(*) AS RCB_Wins_2013
FROM Matches
WHERE Season_Id = (
    SELECT Season_Id FROM Season WHERE Season_Year = 2013
)
AND Match_Winner = (
    SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore'
);

-- 5.	List the top 10 players according to their strike rate in the last 4 seasons. (Objective Question)

SELECT 
    P.Player_Name,
    SUM(B.Runs_Scored) AS Total_Runs,
    COUNT(*) AS Balls_Faced,
    ROUND((SUM(B.Runs_Scored) * 100.0) / COUNT(*), 2) AS Strike_Rate
FROM Ball_by_Ball B
JOIN Matches M ON B.Match_Id = M.Match_Id
JOIN Season S ON M.Season_Id = S.Season_Id
JOIN Player P ON B.Striker = P.Player_Id
WHERE S.Season_Year >= (
    SELECT MAX(Season_Year) - 3 FROM Season
)
GROUP BY B.Striker
HAVING Balls_Faced > 0
ORDER BY Strike_Rate DESC
LIMIT 10;

-- 6.	What are the average runs scored by each batsman considering all the seasons? (Objective Question)

SELECT 
    P.Player_Name,
    SUM(B.Runs_Scored) AS Total_Runs,
    COUNT(DISTINCT B.Match_Id || '-' || B.Innings_No) AS Innings_Played,
    ROUND(1.0 * SUM(B.Runs_Scored) / COUNT(DISTINCT B.Match_Id || '-' || B.Innings_No), 2) AS Average_Runs
FROM Ball_by_Ball B
JOIN Player P ON B.Striker = P.Player_Id
GROUP BY P.Player_Name
ORDER BY Average_Runs DESC;

-- 7.	What are the average wickets taken by each bowler considering all the seasons? (Objective Question)

SELECT 
    p.Player_Name,
    COUNT(DISTINCT b.Match_Id, b.Innings_No) AS Innings_Bowled,
    COUNT(CASE 
              WHEN wt.Kind_Out IS NOT NULL AND ot.Out_Name != 'run out' 
              THEN 1 
         END) AS Total_Wickets,
    ROUND(
        COUNT(CASE 
                  WHEN wt.Kind_Out IS NOT NULL AND ot.Out_Name != 'run out' 
             THEN 1 
             END) * 1.0 / COUNT(DISTINCT b.Match_Id, b.Innings_No), 
        2
    ) AS Average_Wickets
FROM Ball_by_Ball b
JOIN Player p ON b.Bowler = p.Player_Id
LEFT JOIN Wicket_Taken wt 
    ON wt.Match_Id = b.Match_Id 
   AND wt.Over_Id = b.Over_Id 
   AND wt.Ball_Id = b.Ball_Id 
   AND wt.Innings_No = b.Innings_No
LEFT JOIN Out_Type ot 
    ON wt.Kind_Out = ot.Out_Id
GROUP BY p.Player_Name
ORDER BY Average_Wickets DESC;

-- 8.	List all the players who have average runs scored greater than the overall average and who have taken wickets greater than the overall average. (Objective Question)

WITH PlayerRuns AS (
    SELECT 
        Striker AS Player_Id,
        SUM(Runs_Scored) AS Total_Runs,
        COUNT(DISTINCT Match_Id || '-' || Innings_No) AS Innings_Played
    FROM Ball_by_Ball
    GROUP BY Striker
),
PlayerRunAvg AS (
    SELECT 
        Player_Id,
        ROUND(1.0 * Total_Runs / NULLIF(Innings_Played, 0), 2) AS Avg_Runs
    FROM PlayerRuns
),
OverallRunAvg AS (
    SELECT 
        ROUND(AVG(1.0 * Total_Runs / NULLIF(Innings_Played, 0)), 2) AS Overall_Avg_Runs
    FROM PlayerRuns
),
PlayerWickets AS (
    SELECT 
        b.Bowler AS Player_Id,
        COUNT(*) AS Total_Wickets
    FROM Ball_by_Ball b
    JOIN Wicket_Taken w 
      ON b.Match_Id = w.Match_Id 
     AND b.Over_Id = w.Over_Id 
     AND b.Ball_Id = w.Ball_Id 
     AND b.Innings_No = w.Innings_No
    JOIN Out_Type ot ON w.Kind_Out = ot.Out_Id
    WHERE ot.Out_Name NOT IN ('run out', 'retired hurt', 'obstructing the field')
    GROUP BY b.Bowler
),
OverallWicketAvg AS (
    SELECT ROUND(AVG(Total_Wickets), 2) AS Overall_Avg_Wickets FROM PlayerWickets
)
SELECT 
    p.Player_Name,
    pra.Avg_Runs,
    pw.Total_Wickets
FROM Player p
JOIN PlayerRunAvg pra ON p.Player_Id = pra.Player_Id
JOIN OverallRunAvg ora ON 1=1
JOIN PlayerWickets pw ON p.Player_Id = pw.Player_Id
JOIN OverallWicketAvg owa ON 1=1
WHERE pra.Avg_Runs > ora.Overall_Avg_Runs
  AND pw.Total_Wickets > owa.Overall_Avg_Wickets
ORDER BY p.Player_Name;

-- 9.	Create a table rcb_record table that shows the wins and losses of RCB in an individual venue. (Objective Question)
 
SELECT
    v.Venue_Name,
    SUM(CASE 
        WHEN m.Match_Winner = 1 AND (m.Team_1 = 1 OR m.Team_2 = 1) THEN 1
        ELSE 0
    END) AS Wins,
    SUM(CASE 
        WHEN m.Match_Winner IS NOT NULL 
             AND m.Match_Winner != 1 
             AND (m.Team_1 = 1 OR m.Team_2 = 1) THEN 1
        ELSE 0
    END) AS Losses
FROM Matches m
JOIN Venue v ON m.Venue_Id = v.Venue_Id
WHERE (m.Team_1 = 1 OR m.Team_2 = 1)
  AND m.Outcome_type = 1 -- Only count completed matches (normal result)
GROUP BY v.Venue_Name
ORDER BY v.Venue_Name;


-- 10.	What is the impact of bowling style on wickets taken? (Objective Question)

SELECT 
  bs.bowling_skill AS bowling_style,
  COUNT(*) AS total_wickets
FROM 
  Wicket_Taken wt
JOIN 
  Ball_by_Ball bb
  ON wt.Match_Id = bb.Match_Id 
     AND wt.Over_Id = bb.Over_Id 
     AND wt.Ball_Id = bb.Ball_Id 
     AND wt.Innings_No = bb.Innings_No
JOIN 
  Player p ON bb.Bowler = p.Player_Id
JOIN 
  Bowling_Style bs ON p.Bowling_skill = bs.Bowling_Id
GROUP BY 
  bs.bowling_skill
ORDER BY 
  total_wickets DESC;


-- 11.	Write the SQL query to provide a status of whether the performance of the team is better than the previous year's performance on the basis of the number of runs scored by the team in the season and the number of wickets taken. (Objective Question)

WITH RunsPerTeamSeason AS (
    SELECT
        m.Season_Id,
        bb.Team_Batting AS Team_Id,
        SUM(bb.Runs_Scored + COALESCE(er.Extra_Runs, 0)) AS Total_Runs
    FROM Matches m
    JOIN Ball_by_Ball bb ON m.Match_Id = bb.Match_Id
    LEFT JOIN Extra_Runs er ON 
        er.Match_Id = bb.Match_Id AND 
        er.Over_Id = bb.Over_Id AND 
        er.Ball_Id = bb.Ball_Id AND 
        er.Innings_No = bb.Innings_No
    GROUP BY m.Season_Id, bb.Team_Batting
),
WicketsPerTeamSeason AS (
    SELECT
        m.Season_Id,
        bb.Team_Bowling AS Team_Id,
        COUNT(wt.Player_Out) AS Total_Wickets
    FROM Matches m
    JOIN Ball_by_Ball bb ON m.Match_Id = bb.Match_Id
    JOIN Wicket_Taken wt ON 
        wt.Match_Id = bb.Match_Id AND 
        wt.Over_Id = bb.Over_Id AND 
        wt.Ball_Id = bb.Ball_Id AND 
        wt.Innings_No = bb.Innings_No
    GROUP BY m.Season_Id, bb.Team_Bowling
),
Combined AS (
    SELECT 
        r.Season_Id,
        r.Team_Id,
        r.Total_Runs,
        w.Total_Wickets
    FROM RunsPerTeamSeason r
    JOIN WicketsPerTeamSeason w ON r.Season_Id = w.Season_Id AND r.Team_Id = w.Team_Id
),
PerformanceComparison AS (
    SELECT 
        c.Team_Id,
        s.Season_Year,
        c.Total_Runs,
        c.Total_Wickets,
        LAG(c.Total_Runs) OVER (PARTITION BY c.Team_Id ORDER BY s.Season_Year) AS Prev_Runs,
        LAG(c.Total_Wickets) OVER (PARTITION BY c.Team_Id ORDER BY s.Season_Year) AS Prev_Wickets
    FROM Combined c
    JOIN Season s ON c.Season_Id = s.Season_Id
)
SELECT 
    t.Team_Name,
    pc.Season_Year,
    pc.Total_Runs,
    pc.Prev_Runs,
    pc.Total_Wickets,
    pc.Prev_Wickets,
    CASE 
        WHEN pc.Total_Runs > pc.Prev_Runs AND pc.Total_Wickets > pc.Prev_Wickets THEN 'Better'
        WHEN pc.Total_Runs = pc.Prev_Runs AND pc.Total_Wickets = pc.Prev_Wickets THEN 'Same'
        ELSE 'Worse'
    END AS Performance_Status
FROM PerformanceComparison pc
JOIN Team t ON pc.Team_Id = t.Team_Id
WHERE pc.Prev_Runs IS NOT NULL AND pc.Prev_Wickets IS NOT NULL
ORDER BY t.Team_Name, pc.Season_Year;

-- 13.	Using SQL, write a query to find out the average wickets taken by each bowler in each venue. Also, rank the gender according to the average value. (Objective Question)

WITH Wickets_Per_Bowler_Venue AS (
    SELECT
        bb.Bowler,
        m.Venue_Id,
        COUNT(*) AS Total_Wickets
    FROM Wicket_Taken wt
    JOIN Ball_by_Ball bb
        ON wt.Match_Id = bb.Match_Id
        AND wt.Over_Id = bb.Over_Id
        AND wt.Ball_Id = bb.Ball_Id
        AND wt.Innings_No = bb.Innings_No
    JOIN Matches m
        ON wt.Match_Id = m.Match_Id
    GROUP BY bb.Bowler, m.Venue_Id
),
Average_Wickets AS (
    SELECT
        wpbv.Bowler,
        v.Venue_Name,
        AVG(wpbv.Total_Wickets) AS Avg_Wickets,
        bs.Batting_hand
    FROM Wickets_Per_Bowler_Venue wpbv
    JOIN Player p
        ON wpbv.Bowler = p.Player_Id
    JOIN Batting_Style bs
        ON p.Batting_hand = bs.Batting_Id
    JOIN Venue v
        ON wpbv.Venue_Id = v.Venue_Id
    GROUP BY wpbv.Bowler, v.Venue_Name, bs.Batting_hand
),
Gender_Ranked AS (
    SELECT
        Batting_hand,
        AVG(Avg_Wickets) AS Avg_Wickets_By_Hand,
        RANK() OVER (ORDER BY AVG(Avg_Wickets) DESC) AS Gender_Rank
    FROM Average_Wickets
    GROUP BY Batting_hand
)

SELECT * FROM Gender_Ranked;


-- 14.	Which of the given players have consistently performed well in past seasons? (will you use any visualization to solve the problem)  (Objective Question)

WITH Player_Honors AS (
    SELECT
        p.Player_Id,
        p.Player_Name,
        SUM(CASE WHEN p.Player_Id = m.Man_of_the_Match THEN 1 ELSE 0 END) AS MotM_Count,
        SUM(CASE WHEN p.Player_Id = s.Man_of_the_Series THEN 1 ELSE 0 END) AS MoS_Count,
        SUM(CASE WHEN p.Player_Id = s.Orange_Cap THEN 1 ELSE 0 END) AS Orange_Cap_Count,
        SUM(CASE WHEN p.Player_Id = s.Purple_Cap THEN 1 ELSE 0 END) AS Purple_Cap_Count
    FROM Player p
    LEFT JOIN Matches m ON p.Player_Id = m.Man_of_the_Match
    LEFT JOIN Season s ON p.Player_Id IN (s.Man_of_the_Series, s.Orange_Cap, s.Purple_Cap)
    GROUP BY p.Player_Id, p.Player_Name
)

SELECT
    Player_Id,
    Player_Name,
    MotM_Count,
    MoS_Count,
    Orange_Cap_Count,
    Purple_Cap_Count,
    (MotM_Count + MoS_Count + Orange_Cap_Count + Purple_Cap_Count) AS Total_Honors
FROM Player_Honors
WHERE (MotM_Count + MoS_Count + Orange_Cap_Count + Purple_Cap_Count) > 0
ORDER BY Total_Honors DESC;


-- 15.	Are there players whose performance is more suited to specific venues or conditions? (how would you present this using charts?) (Objective Question)

-- Query to check batsman performance by venue

SELECT p.Player_Name,
       v.Venue_Name,
       SUM(b.Runs_Scored) AS Total_Runs,
       ROUND(SUM(b.Runs_Scored)*1.0 / COUNT(DISTINCT m.Match_Id), 2) AS Avg_Runs_Per_Match,
       ROUND((SUM(b.Runs_Scored)*100.0 / COUNT(*)),2) AS Strike_Rate
FROM Ball_by_Ball b
JOIN Matches m ON b.Match_Id = m.Match_Id
JOIN Venue v ON m.Venue_Id = v.Venue_Id
JOIN Player p ON b.Striker = p.Player_Id
GROUP BY p.Player_Name, v.Venue_Name
HAVING SUM(b.Runs_Scored) > 100  -- filter to avoid small samples
ORDER BY p.Player_Name, Avg_Runs_Per_Match DESC;

-- Query to check bowlers performance by venue

SELECT p.Player_Name,
       v.Venue_Name,
       COUNT(*) AS Total_Wickets,
       ROUND(COUNT(*)*1.0 / COUNT(DISTINCT m.Match_Id), 2) AS Avg_Wickets_Per_Match,
       ROUND(SUM(b.Runs_Scored)*1.0 / COUNT(b.Ball_Id), 2) AS Economy_Rate
FROM Wicket_Taken w
JOIN Ball_by_Ball b 
     ON w.Match_Id = b.Match_Id 
    AND w.Over_Id = b.Over_Id 
    AND w.Ball_Id = b.Ball_Id 
    AND w.Innings_No = b.Innings_No
JOIN Matches m ON w.Match_Id = m.Match_Id
JOIN Venue v ON m.Venue_Id = v.Venue_Id
JOIN Player p ON b.Bowler = p.Player_Id   -- ✅ bowler comes from Ball_by_Ball, not Wicket_Taken
GROUP BY p.Player_Name, v.Venue_Name
HAVING COUNT(*) >= 5
ORDER BY p.Player_Name, Avg_Wickets_Per_Match DESC;



-- 1.	How does the toss decision affect the result of the match? (which visualizations could be used to present your answer better) And is the impact limited to only specific venues? 
-- (Subjective Question)

SELECT
    CASE WHEN Toss_Winner = Match_Winner THEN 'Toss Won & Match Won'
         ELSE 'Toss Won & Match Lost'
    END AS Toss_Result,
    COUNT(*) AS Match_Count
FROM Matches
GROUP BY Toss_Result;


SELECT
    td.Toss_Name AS Toss_Decision,
    CASE WHEN m.Toss_Winner = m.Match_Winner THEN 'Win' ELSE 'Lose' END AS Match_Result,
    COUNT(*) AS Match_Count
FROM Matches m
JOIN Toss_Decision td ON m.Toss_Decide = td.Toss_Id
GROUP BY td.Toss_Name, Match_Result;


SELECT
    v.Venue_Name,
    td.Toss_Name AS Toss_Decision,
    CASE WHEN m.Toss_Winner = m.Match_Winner THEN 'Win' ELSE 'Lose' END AS Match_Result,
    COUNT(*) AS Match_Count
FROM Matches m
JOIN Toss_Decision td ON m.Toss_Decide = td.Toss_Id
JOIN Venue v ON m.Venue_Id = v.Venue_Id
GROUP BY v.Venue_Name, td.Toss_Name, Match_Result
ORDER BY v.Venue_Name;


SELECT
    v.Venue_Name,
    COUNT(*) AS Total_Matches,
    SUM(CASE WHEN m.Toss_Winner = m.Match_Winner THEN 1 ELSE 0 END) AS Wins_After_Toss,
    ROUND(SUM(CASE WHEN m.Toss_Winner = m.Match_Winner THEN 1.0 ELSE 0 END)/COUNT(*) * 100, 2) AS Toss_Win_Percentage
FROM Matches m
JOIN Venue v ON m.Venue_Id = v.Venue_Id
GROUP BY v.Venue_Name
ORDER BY Toss_Win_Percentage DESC;


-- 2.	Suggest some of the players who would be best fit for the team.  (Subjective Question)

SELECT 
    p.Player_Id,
    p.Player_Name,
    SUM(b.Runs_Scored) AS total_runs
FROM 
    Ball_by_Ball b
JOIN 
    Player p ON b.Striker = p.Player_Id
GROUP BY 
    p.Player_Id, p.Player_Name
ORDER BY 
    total_runs DESC
LIMIT 5;


SELECT 
    p.Player_Id,
    p.Player_Name,
    COUNT(*) AS wickets
FROM 
    Wicket_Taken w
JOIN 
    Player p ON w.Player_Out = p.Player_Id
WHERE 
    w.Kind_Out NOT IN (
        SELECT Out_Id FROM Out_Type WHERE Out_Name = 'run out'
    )
GROUP BY 
    p.Player_Id, p.Player_Name
ORDER BY 
    wickets DESC
LIMIT 5;


SELECT 
    s.Season_Year,
    p1.Player_Name AS Man_of_the_Series,
    p2.Player_Name AS Orange_Cap,
    p3.Player_Name AS Purple_Cap
FROM 
    Season s
JOIN 
    Player p1 ON s.Man_of_the_Series = p1.Player_Id
JOIN 
    Player p2 ON s.Orange_Cap = p2.Player_Id
JOIN 
    Player p3 ON s.Purple_Cap = p3.Player_Id
ORDER BY 
    s.Season_Year DESC;

-- 4.	Which players offer versatility in their skills and can contribute effectively with both bat and ball? (can you visualize the data for the same) (Subjective Question)


SELECT
  p.Player_Id,
  p.Player_Name,
  COALESCE(b.Total_Runs, 0)   AS Total_Runs,
  COALESCE(w.Total_Wickets, 0) AS Total_Wickets
FROM Player p
LEFT JOIN (
  SELECT Striker AS Player_Id, SUM(COALESCE(Runs_Scored,0)) AS Total_Runs
  FROM Ball_by_Ball
  GROUP BY Striker
) b ON p.Player_Id = b.Player_Id
LEFT JOIN (
  -- count wicket events and attribute them to the bowler for that ball
  SELECT bb.Bowler   AS Player_Id,
         COUNT(*)     AS Total_Wickets
  FROM Wicket_Taken w
  JOIN Ball_by_Ball bb
    ON w.Match_Id = bb.Match_Id
   AND w.Over_Id  = bb.Over_Id
   AND w.Ball_Id  = bb.Ball_Id
   AND w.Innings_No = bb.Innings_No
  GROUP BY bb.Bowler
) w ON p.Player_Id = w.Player_Id
WHERE COALESCE(b.Total_Runs,0) > 0
  AND COALESCE(w.Total_Wickets,0) > 0
ORDER BY Total_Runs DESC, Total_Wickets DESC;


-- 5.	Are there players whose presence positively influences the morale and performance of the team? (Justify your answer using visualization) (Subjective Question)
-- (Subjective Question)


SELECT 
    p.Player_Name,
    COUNT(*) AS Matches_Played,
    SUM(CASE WHEN m.Match_Winner = pm.Team_Id THEN 1 ELSE 0 END) AS Matches_Won,
    ROUND(100.0 * SUM(CASE WHEN m.Match_Winner = pm.Team_Id THEN 1 ELSE 0 END) / COUNT(*), 2) AS Win_Percentage
FROM Player_Match pm
JOIN Matches m ON pm.Match_Id = m.Match_Id
JOIN Player p ON pm.Player_Id = p.Player_Id
WHERE m.Match_Winner IS NOT NULL
GROUP BY p.Player_Name
HAVING COUNT(*) >= 10  -- optional filter: min matches to qualify
ORDER BY Win_Percentage DESC, Matches_Played DESC;


-- 6.	What would you suggest to RCB before going to the mega auction? (Subjective Question)

-- SQL query to find RCB batters with highest strike rate in overs 16–20 and compare with other teams.

SELECT p.Player_Name, 
       ROUND(SUM(bbb.Runs_Scored)*100.0 / COUNT(*), 2) AS Strike_Rate
FROM Ball_by_Ball bbb
JOIN Player p ON bbb.Striker = p.Player_Id
JOIN Player_Match pm ON p.Player_Id = pm.Player_Id
JOIN Team t ON pm.Team_Id = t.Team_Id
WHERE t.Team_Name = 'Royal Challengers Bangalore'
  AND bbb.Over_Id BETWEEN 16 AND 20
GROUP BY p.Player_Name
ORDER BY Strike_Rate DESC;

-- 	Calculate average runs for top-3 batting positions.

SELECT p.Player_Name,
       ROUND(SUM(bbb.Runs_Scored)*1.0 / COUNT(DISTINCT bbb.Match_Id), 2) AS Avg_Runs
FROM Ball_by_Ball bbb
JOIN Player p ON bbb.Striker = p.Player_Id
JOIN Player_Match pm ON p.Player_Id = pm.Player_Id
JOIN Team t ON pm.Team_Id = t.Team_Id
WHERE t.Team_Name = 'Royal Challengers Bangalore'
  AND bbb.Striker_Batting_Position <= 3
GROUP BY p.Player_Name
ORDER BY Avg_Runs DESC;

-- 	SQL query to calculate economy rate in overs 16-20.

SELECT p.Player_Name,
       ROUND(SUM(bbb.Runs_Scored + COALESCE(er.Extra_Runs,0)) * 6.0 / COUNT(*), 2) AS Economy_Rate
FROM Ball_by_Ball bbb
JOIN Player p ON bbb.Bowler = p.Player_Id
JOIN Player_Match pm ON p.Player_Id = pm.Player_Id
JOIN Team t ON pm.Team_Id = t.Team_Id
LEFT JOIN Extra_Runs er ON bbb.Match_Id = er.Match_Id
                       AND bbb.Over_Id = er.Over_Id
                       AND bbb.Ball_Id = er.Ball_Id
                       AND bbb.Innings_No = er.Innings_No
WHERE t.Team_Name = 'Royal Challengers Bangalore'
  AND bbb.Over_Id BETWEEN 16 AND 20
GROUP BY p.Player_Name
ORDER BY Economy_Rate ASC;

-- 	SQL query to count wickets between overs 7-15.

SELECT p.Player_Name, COUNT(*) AS Wickets
FROM Wicket_Taken w
JOIN Player p ON w.Player_Out = p.Player_Id
JOIN Ball_by_Ball bbb ON w.Match_Id = bbb.Match_Id
                     AND w.Over_Id = bbb.Over_Id
                     AND w.Ball_Id = bbb.Ball_Id
                     AND w.Innings_No = bbb.Innings_No
JOIN Player_Match pm ON bbb.Bowler = pm.Player_Id
JOIN Team t ON pm.Team_Id = t.Team_Id
WHERE t.Team_Name = 'Royal Challengers Bangalore'
  AND bbb.Over_Id BETWEEN 7 AND 15
GROUP BY p.Player_Name
ORDER BY Wickets DESC;


-- 7.	What do you think could be the factors contributing to the high-scoring matches and the impact on viewership and strategies?  (Subjective Question)

SELECT 
    m.Match_Id,
    s.Season_Year,
    v.Venue_Name,
    SUM(b.Runs_Scored + COALESCE(e.Extra_Runs, 0)) AS total_runs,
    SUM(COALESCE(e.Extra_Runs, 0)) AS total_extras
FROM Matches m
JOIN Season s ON m.Season_Id = s.Season_Id
JOIN Venue v ON m.Venue_Id = v.Venue_Id
JOIN Ball_by_Ball b ON m.Match_Id = b.Match_Id
LEFT JOIN Extra_Runs e 
       ON b.Match_Id = e.Match_Id 
      AND b.Over_Id = e.Over_Id 
      AND b.Ball_Id = e.Ball_Id 
      AND b.Innings_No = e.Innings_No
GROUP BY m.Match_Id, s.Season_Year, v.Venue_Name
HAVING SUM(b.Runs_Scored + COALESCE(e.Extra_Runs, 0)) > 350
ORDER BY total_runs DESC;


-- 8.	Analyze the impact of home-ground advantage on team performance and identify strategies to maximize this advantage for RCB.  
-- (Subjective Question)


SELECT 
    CASE 
        WHEN m.Team_1 = t.Team_Id THEN 'Home'
        ELSE 'Away'
    END AS Match_Type,
    COUNT(*) AS Total_Matches,
    SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) AS Wins,
    ROUND(100.0 * SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) / COUNT(*), 2) AS Win_Percentage
FROM Matches m
JOIN Team t 
    ON t.Team_Name = 'Royal Challengers Bangalore'
JOIN Venue v 
    ON m.Venue_Id = v.Venue_Id
JOIN City c 
    ON v.City_Id = c.City_Id
WHERE c.City_Name = 'Bangalore' -- Home city filter
   OR m.Team_1 = t.Team_Id 
   OR m.Team_2 = t.Team_Id
GROUP BY Match_Type;


-- 11.	In the "Match" table, some entries in the "Opponent_Team" column are incorrectly spelled as "Delhi_Capitals" instead of "Delhi_Daredevils". Write an SQL query to replace all occurrences of "Delhi_Capitals" with "Delhi_Daredevils". 
-- (Subjective Question)

SET SQL_SAFE_UPDATES = 0;

UPDATE Team
SET Team_Name = "Delhi_Daredevils"
where Team_Name = "Delhi Daredevils"
AND Team_Id IS NOT NULL;
select * from Team;


-- 9.	Come up with a visual and analytical analysis of the RCB's past season's performance and potential reasons for them not winning a trophy.
-- (Subjective Question)
 
 -- Batting vs Bowling Comparison (Top-3 vs Middle Order Batting)
 
 -- Average runs of Top 3 (positions 1–3)
SELECT 'Top 3' AS Category,
       ROUND(SUM(bbb.Runs_Scored)*1.0 / COUNT(DISTINCT bbb.Match_Id), 2) AS Avg_Runs
FROM Ball_by_Ball bbb
JOIN Player_Match pm ON bbb.Striker = pm.Player_Id
JOIN Team t ON pm.Team_Id = t.Team_Id
WHERE t.Team_Name = 'Royal Challengers Bangalore'
  AND bbb.Striker_Batting_Position <= 3

UNION ALL

-- Average runs of Middle Order (positions 4–7)
SELECT 'Middle Order' AS Category,
       ROUND(SUM(bbb.Runs_Scored)*1.0 / COUNT(DISTINCT bbb.Match_Id), 2) AS Avg_Runs
FROM Ball_by_Ball bbb
JOIN Player_Match pm ON bbb.Striker = pm.Player_Id
JOIN Team t ON pm.Team_Id = t.Team_Id
WHERE t.Team_Name = 'Royal Challengers Bangalore'
  AND bbb.Striker_Batting_Position BETWEEN 4 AND 7;


-- Phase-wise Bowling Weakness (Economy Rate by Over Phase)

SELECT CASE 
           WHEN bbb.Over_Id BETWEEN 1 AND 6 THEN 'Powerplay (1-6)'
           WHEN bbb.Over_Id BETWEEN 7 AND 15 THEN 'Middle Overs (7-15)'
           WHEN bbb.Over_Id BETWEEN 16 AND 20 THEN 'Death Overs (16-20)'
       END AS Phase,
       ROUND(SUM(bbb.Runs_Scored + COALESCE(er.Extra_Runs,0)) * 6.0 / COUNT(*), 2) AS Economy_Rate
FROM Ball_by_Ball bbb
JOIN Player_Match pm ON bbb.Bowler = pm.Player_Id
JOIN Team t ON pm.Team_Id = t.Team_Id
LEFT JOIN Extra_Runs er 
       ON bbb.Match_Id = er.Match_Id 
      AND bbb.Over_Id = er.Over_Id
      AND bbb.Ball_Id = er.Ball_Id
      AND bbb.Innings_No = er.Innings_No
WHERE t.Team_Name = 'Royal Challengers Bangalore'
GROUP BY Phase
ORDER BY MIN(bbb.Over_Id);




SHOW VARIABLES LIKE '%timeout%';
SHOW VARIABLES LIKE 'max_allowed_packet';

SET GLOBAL max_allowed_packet = 268435456;

SET GLOBAL max_allowed_packet = 536870912;



-- Extras Discipline (Runs vs Extras per Season)

WITH rcb_matches AS (
  SELECT m.Match_Id, m.Season_Id
  FROM Matches m
  JOIN Team t1 ON m.Team_1 = t1.Team_Id
  JOIN Team t2 ON m.Team_2 = t2.Team_Id
  WHERE t1.Team_Name = 'Royal Challengers Bangalore'
     OR t2.Team_Name = 'Royal Challengers Bangalore'
),
per_match AS (
  SELECT b.Match_Id,
         SUM(b.Runs_Scored + COALESCE(e.Extra_Runs,0)) AS total_runs,
         SUM(COALESCE(e.Extra_Runs,0))               AS total_extras
  FROM Ball_by_Ball b
  LEFT JOIN Extra_Runs e
         ON  e.Match_Id   = b.Match_Id
         AND e.Innings_No = b.Innings_No
         AND e.Over_Id    = b.Over_Id
         AND e.Ball_Id    = b.Ball_Id
  WHERE b.Match_Id IN (SELECT Match_Id FROM rcb_matches)
  GROUP BY b.Match_Id
)
SELECT s.Season_Year,
       SUM(pm.total_runs)   AS Total_Runs,
       SUM(pm.total_extras) AS Total_Extras
FROM per_match pm
JOIN rcb_matches rm ON rm.Match_Id = pm.Match_Id
JOIN Season s       ON s.Season_Id = rm.Season_Id
GROUP BY s.Season_Year
ORDER BY s.Season_Year;

-- SQL Query for Home vs away performance  (Win%)

SELECT 
    CASE 
        WHEN c.City_Name = 'Bangalore' THEN 'Home'
        ELSE 'Away'
    END AS Match_Type,
    COUNT(*) AS Total_Matches,
    SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) AS Wins,
    ROUND(100.0 * SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) / COUNT(*), 2) AS Win_Percentage
FROM Matches m
JOIN Team t ON (m.Team_1 = t.Team_Id OR m.Team_2 = t.Team_Id)
JOIN Venue v ON m.Venue_Id = v.Venue_Id
JOIN City c ON v.City_Id = c.City_Id
WHERE t.Team_Name = 'Royal Challengers Bangalore'
GROUP BY Match_Type;

-- Knockout vs League Stage (Performance Split)

SELECT 
    CASE 
        WHEN m.Outcome_type IN (2,3) OR m.Win_Type IN (2,3,4) 
             THEN 'Knockout'
        ELSE 'League'
    END AS Stage,
    COUNT(*) AS Total_Matches,
    SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) AS Wins,
    ROUND(100.0 * SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) / COUNT(*), 2) AS Win_Percentage
FROM Matches m
JOIN Team t 
    ON (m.Team_1 = t.Team_Id OR m.Team_2 = t.Team_Id)
WHERE t.Team_Name = 'Royal Challengers Bangalore'
GROUP BY Stage;


-- 12.	Can you derive more KPIs for the team strategy?  (Objective Questions)

-- Batting KPIs
-- Runs by Phase (Powerplay, Middle, Death)

SELECT 
    b.Striker AS Player_Id,
    p.Player_Name,
    CASE 
        WHEN b.Over_Id BETWEEN 1 AND 6 THEN 'Powerplay (1-6)'
        WHEN b.Over_Id BETWEEN 7 AND 15 THEN 'Middle Overs (7-15)'
        ELSE 'Death Overs (16-20)'
    END AS Phase,
    SUM(b.Runs_Scored) AS Total_Runs
FROM Ball_by_Ball b
JOIN Player p ON b.Striker = p.Player_Id
GROUP BY b.Striker, p.Player_Name, Phase;

-- Batting KPIs
-- Boundary % & Dot Ball %

SELECT 
    b.Striker AS Player_Id,
    p.Player_Name,
    SUM(CASE WHEN b.Runs_Scored = 0 THEN 1 ELSE 0 END) AS Dot_Balls,
    SUM(CASE WHEN b.Runs_Scored = 4 THEN 1 ELSE 0 END) AS Fours,
    SUM(CASE WHEN b.Runs_Scored = 6 THEN 1 ELSE 0 END) AS Sixes,
    COUNT(*) AS Total_Balls
FROM Ball_by_Ball b
JOIN Player p ON b.Striker = p.Player_Id
GROUP BY b.Striker, p.Player_Name;

-- Bowling KPIs
-- Bowling Economy & Strike Rate

SELECT 
    b.Bowler AS Player_Id,
    p.Player_Name,
    SUM(b.Runs_Scored) AS Runs_Conceded,
    COUNT(*) AS Balls_Bowled,
    COUNT(DISTINCT w.Player_Out) AS Wickets
FROM Ball_by_Ball b
JOIN Player p ON b.Bowler = p.Player_Id
LEFT JOIN Wicket_Taken w 
    ON b.Match_Id = w.Match_Id 
   AND b.Over_Id = w.Over_Id 
   AND b.Ball_Id = w.Ball_Id 
   AND b.Innings_No = w.Innings_No
GROUP BY b.Bowler, p.Player_Name;

-- Bowling KPIs
-- Phase-Wise Bowling Impact

SELECT 
    b.Bowler AS Player_Id,
    p.Player_Name,
    CASE 
        WHEN b.Over_Id BETWEEN 1 AND 6 THEN 'Powerplay (1-6)'
        WHEN b.Over_Id BETWEEN 7 AND 15 THEN 'Middle Overs (7-15)'
        ELSE 'Death Overs (16-20)'
    END AS Phase,
    SUM(b.Runs_Scored) AS Runs_Conceded,
    COUNT(DISTINCT w.Player_Out) AS Wickets
FROM Ball_by_Ball b
JOIN Player p ON b.Bowler = p.Player_Id
LEFT JOIN Wicket_Taken w 
    ON b.Match_Id = w.Match_Id 
   AND b.Over_Id = w.Over_Id 
   AND b.Ball_Id = w.Ball_Id 
   AND b.Innings_No = w.Innings_No
GROUP BY b.Bowler, p.Player_Name, Phase;


-- Team & Match KPIs as Toss Impact on Match Result

SELECT 
    t.Team_Name AS Toss_Winner,
    td.Toss_Name AS Toss_Decision,
    COUNT(CASE WHEN m.Toss_Winner = m.Match_Winner THEN 1 END) AS Wins_After_Toss,
    COUNT(CASE WHEN m.Toss_Winner <> m.Match_Winner THEN 1 END) AS Losses_After_Toss
FROM Matches m
JOIN Team t ON m.Toss_Winner = t.Team_Id
JOIN Toss_Decision td ON m.Toss_Decide = td.Toss_Id
GROUP BY t.Team_Name, td.Toss_Name;

-- Team & Match KPIs for chasing efficiency

SELECT 
    CASE WHEN m.Win_Type = 1 THEN 'Batting First'
         ELSE 'Chasing'
    END AS Win_Scenario,
    COUNT(*) AS Matches_Won
FROM Matches m
WHERE m.Match_Winner IS NOT NULL
GROUP BY Win_Scenario;

-- Team & Match KPIs as venue advantage –

SELECT 
    v.Venue_Name,
    t.Team_Name,
    COUNT(*) AS Wins
FROM Matches m
JOIN Venue v ON m.Venue_Id = v.Venue_Id
JOIN Team t ON m.Match_Winner = t.Team_Id
GROUP BY v.Venue_Name, t.Team_Name;




