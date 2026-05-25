/************** ASPIRE **********************/
/* This is a sample of STATA code to be used alongside an R .rmd file for data visualization. 
/* This work was performed as a pro-bono consultant to perform a program evaluation for 
/* Aspire! Afterschool Learning, analyzing reading and homework outcomes for 82 low-income,
/* predominantly Hispanic students across three school years (2016–2019) using descriptive 
/* statistical analysis.
/********************************************/

clear
set more off 
global data "/Users/yaser/Desktop/Georgetown/Aspire/Semester2/Data"



/* CHECK THE DATA.*/
use "/Users/yaser/Desktop/Georgetown/Aspire/Semester2/Data/Results Spreadsheet 2018-2019_AMill.dta" 
doedit
destring Reading1Q, replace
destring Reading2Q , replace
destring Reading3Q , replace
destring Reading4Q , replace
rename Improved_ Improved
save "/Users/yaser/Desktop/Georgetown/Aspire/Semester2/Data/Results Spreadsheet 2018-2019_AMill.dta" , replace

use "/Users/yaser/Desktop/Georgetown/Aspire/Semester2/Data/Results Spreadsheet 2018-2019_BG.dta"
destring Grade, replace
destring Reading1Q, replace
rename Improved_ Improved
rename Miximum Maximum
rename Comparison_of_Grade_level___Quar First_quarter_minus_grade
save "/Users/yaser/Desktop/Georgetown/Aspire/Semester2/Data/Results Spreadsheet 2018-2019_BG.dta", replace

use "/Users/yaser/Desktop/Georgetown/Aspire/Semester2/Data/Results Spreadsheet 2018-2019_VG.dta"
rename Reading Reading1Q
rename Reading0 Reading2Q
rename Reading1 Reading3Q
rename Reading2 Reading4Q
rename Miximum Maximum
rename Comparison_of_Grade_level___Quar First_quarter_minus_grade
rename Comparison_of_Quarter_1___Quarte Last_quarter_attended_minus_firs
save "/Users/yaser/Desktop/Georgetown/Aspire/Semester2/Data/Results Spreadsheet 2018-2019_VG.dta", replace

use "/Users/yaser/Desktop/Georgetown/Aspire/Semester2/Data/Results Spreadsheet 2018-2019_WF.dta"
rename Reading Reading1Q
rename Reading0 Reading2Q
rename Reading1 Reading3Q
rename Reading2 Reading4Q
rename Miximum Maximum
rename Comparison_of_Grade_level___Quar First_quarter_minus_grade
rename Comparison_of_Quarter_1___Quarte Last_quarter_attended_minus_firs
save "/Users/yaser/Desktop/Georgetown/Aspire/Semester2/Data/Results Spreadsheet 2018-2019_WF.dta", replace

****** APPEND THE FILES
use "/Users/yaser/Desktop/Georgetown/Aspire/Semester2/Data/Results Spreadsheet 2018-2019_AMill.dta"
append using "/Users/yaser/Desktop/Georgetown/Aspire/Semester2/Data/Results Spreadsheet 2018-2019_BG.dta" "/Users/yaser/Desktop/Georgetown/Aspire/Semester2/Data/Results Spreadsheet 2018-2019_VG.dta" "/Users/yaser/Desktop/Georgetown/Aspire/Semester2/Data/Results Spreadsheet 2018-2019_WF.dta"
** (note: variable School was str14, now strL to accommodate using data's values)

tab school,m
/*
. tab School

                          School |      Freq.     Percent        Cum.
---------------------------------+-----------------------------------
                        Abingdon |          2        2.44        2.44
                        Barcroft |         13       15.85       18.29
              Barrett Elementary |          7        8.54       26.83
                        Campbell |          4        4.88       31.71
                  Carlin Springs |         18       21.95       53.66
                       Claremont |         15       18.29       71.95
                  Hoffman-Boston |          2        2.44       74.39
                             Key |          1        1.22       75.61
                        Oakridge |          3        3.66       79.27
                   Patrick Henry |          3        3.66       82.93
                        Randolph |          9       10.98       93.90
St. Thomas More Cathedral School |          5        6.10      100.00
---------------------------------+-----------------------------------
                           Total |         82      100.00
*/


recast str35 School /* strL would be problematic if you need to do a merge */

rename First_quarter_minus_grade pretest_grade
label variable pretest_grade "1Q_minus_grade - comp btw BL scores and grade level: + ahead of grade level, - behind grade level"

rename Last_quarter_attended_minus_firs improved
label variable improved "LastQ_minus_1Q - Improvement after attending Aspire: + ahead of grade level, - behind grade level"

rename Last_quarter_minus_grade posttest_grade
label variable posttest_grade "LastQ_minus_grade - comp btw EL scores and grade level after attending Aspire, + ahead of grade level, - behind grade level"

gen English_learner=1 if ESOL_or_HILT=="Y"
replace English_learner=0 if ESOL_or_HILT=="N"
replace English_learner=. if ESOL_or_HILT==""
label variable English_learner "Indicator of English learner status"
drop ESOL_or_HILT

gen Special_education=1 if IEP_or_504=="Y"
replace Special_education=0 if IEP_or_504=="N"
replace Special_education=. if IEP_or_504==""
label variable Special_education "Indicator special education status"
drop IEP_or_504

gen Race=1 if Student_of_Color=="Y"
replace Race=0 if Student_of_Color=="N"
replace Race=. if Student_of_Color==""
label variable Race "Indicator of race/ethnicity - =0 means White students, =1 means minority students"
drop Student_of_Color

gen Second_year=1 if _2nd_Year_Returner=="Y"
replace Second_year=0 if _2nd_Year_Returner=="N"
replace Second_year=. if _2nd_Year_Returner==""
label variable Second_year "Indicator of of second year returner status"
drop _2nd_Year_Returner

gen Third_year=1 if _3rd_Year_Returner=="Y"
replace Third_year=0 if _3rd_Year_Returner=="N"
replace Third_year=. if _3rd_Year_Returner==""
label variable Third_year "Indicator of of second year returner status"
drop _3rd_Year_Returner

gen Behind_improved=1 if Started_behind_and_improved=="Y"
replace Behind_improved=0 if Started_behind_and_improved=="N"
replace Behind_improved=. if Started_behind_and_improved==""
labe variable Behind_improved "Indicator of whether students started behind the level and improved"
drop Started_behind_and_improved


/* TO CREATE A NUMERIC ID TO HIDE NAMES */

encode Student_Name, gen(studentnum) /* NUMERIC VERSION OF STUDENT NAME */
label values studentnum . /*DELETE'S THE VALUE LABEL FOR STUDENT NUMBER */
